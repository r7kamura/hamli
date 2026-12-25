# frozen_string_literal: true

require_relative 'attribute_renderer'
require_relative 'literal'
require_relative 'unsupported_feature_error'

module Hamli
  class AttributeCompiler
    def initialize(nodes, options)
      @escape = options.fetch(:escape_attrs, true) != false
      @quote = options.fetch(:attr_quote, '"').to_s
      @xhtml = options[:format] == :xhtml
      @single_group = nodes.one?(AttributesGroupNode)
      @shorthand = {}
      @argument_line = @field_line = nodes.first.location.start_line
      @arguments = []
      @constants = {}
      @fields = {}
      nodes.each do |node|
        case node
        when ClassNode
          (@shorthand['class'] ||= []) << node.value
        when ObjectReferenceNode
          @fields = nil
          @reference = "::Hamli::AttributeRenderer.reference(#{node.content_location.slice})"
        when IdNode
          @shorthand['id'] = node.value
        else
          @arguments << argument(node)
        end
      end
      @variable_prefix = variable_prefix(nodes.first.location.source.text, options[:buffer]) if @fields && @fields.size > 1
      @arguments << @reference if @reference
      @shorthand['class'] = @shorthand['class'].join(' ') if @shorthand.key?('class')
    end

    def each_instruction(&)
      if !@fields || @shorthand.keys.intersect?(@fields.keys + @constants.keys)
        groups = @shorthand.empty? ? @arguments : [@shorthand.inspect, *@arguments]
        yield :attributes, "#{renderer}.render(#{groups.join(', ')})"
        return
      end

      unless @variable_prefix
        emit_fields(@fields, &)
        return
      end

      # Evaluate in source order before emitting attributes in name order.
      variables = @fields.keys.each_with_index.to_h { |name, index| [name, "#{@variable_prefix}#{index}"] }
      expressions = @fields.values.map { |source| "(#{source})" }
      yield :code, "#{variables.values.join(', ')} = #{expressions.join(', ')}"
      emit_fields(variables, &)
    end

    private

    def variable_prefix(source, buffer)
      prefix = '_hamli_attribute_'
      prefix = "_#{prefix}" while source.include?(prefix) || buffer.to_s.include?(prefix)
      prefix
    end

    def emit_fields(expressions, &block)
      constants = @shorthand.merge(@constants)
      (constants.keys + expressions.keys).sort.each do |name|
        if constants.key?(name)
          yield :static, AttributeRenderer.new(@escape, @quote, @xhtml).format_attribute(name, constants[name])
        else
          emit_field(name, expressions.fetch(name), &block)
        end
      end
    end

    def emit_field(name, value)
      if AttributeRenderer.special?(name)
        yield :attributes, "#{renderer}.format_attribute(#{name.dump}, (#{value}))"
        return
      end

      yield :static, " #{name}=#{@quote}"
      if @interpolation && @fields.one? && !%w[class id].include?(name)
        prefix, expression, suffix = @interpolation
        yield :static, @escape ? ERB::Escape.html_escape(prefix) : prefix
        yield :dynamic, @escape ? "::ERB::Escape.html_escape((#{expression}).to_s)" : "(#{expression}).to_s"
        yield :static, (@escape ? ERB::Escape.html_escape(suffix) : suffix) + @quote
        return
      end

      text = case name
             when 'class' then "::Hamli::AttributeRenderer.class_value((#{value}))"
             when 'id' then "::Hamli::AttributeRenderer.id_value((#{value}))"
             else "(#{value}).to_s"
             end
      yield :dynamic, @escape ? "::ERB::Escape.html_escape(#{text})" : text
      yield :static, @quote
    end

    def renderer
      "::Hamli::AttributeRenderer.new(#{@escape}, #{@quote.dump}, #{@xhtml})"
    end

    def argument(node)
      case node
      when HashAttributesNode
        padding = advance_to(node.location.start_line)
        source = hash_argument(node)
        @argument_line += source.count("\n")
        padding + source
      when HtmlAttributesNode
        "{#{node.attributes.map { |attribute| html_pair(attribute) }.join(', ')}}"
      else raise UnsupportedFeatureError.new(node.location, node.class.name)
      end
    end

    def html_pair(attribute)
      value = html_value(attribute.value)
      padding = advance_to((attribute.value || attribute).location.start_line)
      record(attribute.name, value, Literal.parse(value))
      @argument_line += value.count("\n")
      "#{attribute.name.dump} => #{padding}#{value}"
    end

    def html_value(node)
      return 'true' unless node

      source = node.slice
      return source unless source.start_with?("'") && source.include?('#{')

      interpolated_html_value(node)
    end

    def interpolated_html_value(node)
      content = node.content_location
      offset = content.start_byte_offset
      result = +'"'
      node.each_child do |expression|
        result << html_fragment(content.source.text, offset, expression.location.start_byte_offset) << expression.slice
        offset = expression.location.end_byte_offset
      end
      result << html_fragment(content.source.text, offset, content.end_byte_offset) << '"'
    end

    def html_fragment(source, first, last)
      source.byteslice(first...last).gsub(/\\(.)/, '\1').dump[1...-1]
    end

    def advance_to(line)
      padding = "\n" * (line - @argument_line)
      @argument_line = line
      padding
    end

    def hash_argument(node)
      source = node.ruby_source
      source = source.gsub(/\n[ \t]+/, "\n") if source.include?("\n")
      parsed = Prism.parse(source)
      hash = parsed.value.statements.body.first
      unless parsed.success? && hash.is_a?(Prism::HashNode) && !(source.include?("\n") && source.include?('<<'))
        @fields = nil
        return parsed.success? ? source : "*[#{source[1...-1]}]"
      end

      names = hash.elements.filter_map { |pair| pair.key.unescaped if literal_pair?(pair) }
      @fields = nil unless names.uniq.size == hash.elements.size
      hash.elements.each { |pair| record_pair(pair) } if @fields
      @fields = nil if source.include?("\n") && @fields&.any?
      source
    end

    def record_pair(pair)
      unless literal_pair?(pair)
        @fields = nil
        return
      end

      name = pair.key.unescaped
      nested = pair.value
      if @single_group && %w[data aria].include?(name) && nested.is_a?(Prism::HashNode)
        record_nested(name, nested)
      else
        record(name, nested.slice, nested)
      end
    end

    def record_nested(prefix, hash)
      hash.elements.each do |pair|
        unless literal_pair?(pair)
          @fields = nil
          break
        end
        name = "#{prefix}-#{pair.key.unescaped.tr('_', '-')}"
        record(name, pair.value.slice, pair.value)
      end
    end

    def literal_pair?(pair)
      pair.is_a?(Prism::AssocNode) &&
        !pair.value.is_a?(Prism::ImplicitNode) &&
        (pair.key.is_a?(Prism::SymbolNode) || pair.key.is_a?(Prism::StringNode))
    end

    def literal_hash(node)
      node.elements.each_with_object({}) do |pair, result|
        return Literal::DYNAMIC unless literal_pair?(pair)

        key = pair.key.unescaped
        return Literal::DYNAMIC if result.key?(key) || !AttributeRenderer.valid_name?(key)

        item = pair.value.is_a?(Prism::HashNode) ? literal_hash(pair.value) : Literal.value(pair.value)
        return Literal::DYNAMIC if item.equal?(Literal::DYNAMIC) || item.is_a?(Array)

        result[key] = item
      end
    end

    def record_field(name, value, parts = nil)
      padding = "\n" * (@argument_line - @field_line)
      @field_line = @argument_line
      @fields[name] = padding + value
      @interpolation = [parts.first, padding + parts[1], parts.last] if parts
    end

    def record(name, value, node)
      return unless @fields

      if !AttributeRenderer.valid_name?(name) || @fields.key?(name) || @constants.key?(name) ||
         value.empty? || value.include?("\n")
        @fields = nil
        return
      end

      if node.is_a?(Prism::InterpolatedStringNode)
        parts = Literal.string_parts(node)
        if parts&.size == 3
          record_field(name, value, parts)
          return
        end
        literal = parts ? parts.first : Literal::DYNAMIC
      elsif node.is_a?(Prism::HashNode) && name.start_with?('data-', 'aria-')
        literal = literal_hash(node)
      else
        literal = Literal.value(node)
      end
      if literal.equal?(Literal::DYNAMIC) || (literal.is_a?(Array) && !%w[class id].include?(name))
        record_field(name, value)
        return
      end

      @constants[name] = case name
                         when 'class' then AttributeRenderer.class_value(literal)
                         when 'id' then AttributeRenderer.id_value(literal)
                         else literal
                         end
    end
  end
end
