# frozen_string_literal: true

require 'erb/escape'
require 'prism'

module Hamli
  class AttributeCompiler
    def initialize(nodes, options)
      @escape = options.fetch(:escape_attrs, true) != false
      @quote = options.fetch(:attr_quote, '"').to_s
      @xhtml = options[:format] == :xhtml
      @filename = options[:filename]
      @single_group = nodes.one?(AttributesGroupNode)
      @argument_line = @field_line = nodes.first.location.start_line
      @arguments = []
      @constants = {}
      @fields = {}
      collect_arguments(nodes)
      use_runtime_rendering if overlapping_nested_names?
      @variable_prefix = variable_prefix(nodes.first.location.source.text, options[:buffer]) if variables_required?
    end

    def each_instruction(&)
      unless @fields
        yield :attributes, "#{renderer}.render(#{@arguments.join(', ')})"
        return
      end

      unless @variable_prefix
        emit_fields(@fields, &)
        return
      end

      # Evaluate in source order before emitting attributes in name order.
      variables = {}
      expressions = @fields.map do |name, source|
        variables[name] = "#{@variable_prefix}#{variables.size}"
        "(#{source})"
      end
      yield :code, "#{variables.values.join(', ')} = #{expressions.join(', ')}"
      emit_fields(variables, &)
    end

    private

    def collect_arguments(nodes)
      shorthand = {}
      reference = nil
      nodes.each do |node|
        case node
        when ClassNode
          (shorthand['class'] ||= []) << node.value
        when ObjectReferenceNode
          @fields = nil
          reference = "::Hamli::AttributeRenderer.reference(#{PipeContinuations.join(node.content_location.slice)})"
        when IdNode
          shorthand['id'] = node.value
        else
          @arguments << argument(node)
          merge_html_before_hash if node.is_a?(HtmlAttributesNode) && @arguments.size == 2
        end
      end
      @arguments << reference if reference
      return if shorthand.empty?

      shorthand['class'] = shorthand['class'].join(' ') if shorthand.key?('class')
      if @fields&.key?('class') && shorthand.keys == ['class'] && mergeable_class?
        @shorthand_class = shorthand.fetch('class')
        return
      end

      if @fields && shorthand.none? { |name, _| recorded?(name) }
        @constants.merge!(shorthand)
      else
        @fields = nil
        @arguments.unshift(shorthand.inspect)
      end
    end

    def mergeable_class?
      @single_group && @hash && @hash.elements.all? do |pair|
        pair.key.unescaped == 'class' ||
          (AttributeRenderer::NESTED_PREFIXES.key?(pair.key.unescaped) && pair.value.is_a?(Prism::HashNode) && pair.value.elements.one?)
      end
    end

    def overlapping_nested_names?
      return false unless @fields

      names = @fields.keys | @constants.keys
      names.combination(2).any? do |first, second|
        first, second = second, first if first.size > second.size
        second.start_with?("#{first}-") && AttributeRenderer.nested_name?(first) && !AttributeRenderer::NESTED_PREFIXES.key?(first)
      end
    end

    def use_runtime_rendering
      shorthand = @constants.slice('class', 'id')
      shorthand['class'] = [@shorthand_class, shorthand['class']].compact.join(' ') if @shorthand_class
      @arguments.unshift(shorthand.inspect) unless shorthand.empty?
      @fields = nil
    end

    def merge_html_before_hash
      @arguments = ["*[#{@arguments.join(', ')}].rotate!(-1)"]
    end

    def variables_required?
      return false if !@fields || @fields.empty?

      @fields.size > 1 || AttributeRenderer::BOOLEAN_NAMES.key?(@fields.keys.first)
    end

    def variable_prefix(source, buffer)
      prefix = '_hamli_attribute_'
      prefix = "_#{prefix}" while source.include?(prefix) || buffer.to_s.include?(prefix)
      prefix
    end

    def emit_fields(expressions, &block)
      formatter = nil
      names = @constants.keys
      names.concat(expressions.keys) unless expressions.empty?
      names.sort!.each do |name|
        if @constants.key?(name)
          formatter ||= AttributeRenderer.new(@escape, @quote, @xhtml, @filename)
          yield :static, formatter.format_valid_attribute(name, @constants[name])
        else
          emit_field(name, expressions.fetch(name), &block)
        end
      end
    end

    def emit_field(name, value)
      if AttributeRenderer.special?(name)
        expression = "#{renderer}.format_valid_attribute(#{name.dump}, (#{value}))"
        if AttributeRenderer::BOOLEAN_NAMES.key?(name)
          enabled = @xhtml ? " #{name}=#{@quote}#{name}#{@quote}" : " #{name}"
          expression = "true.equal?(#{value}) ? #{enabled.dump}.freeze : (false.equal?(#{value}) || nil.equal?(#{value})) ? ''.freeze : #{expression}"
        end
        yield :attributes, expression
        return
      end

      yield :static, " #{name}=#{@quote}"
      method = AttributeRenderer::VALUE_METHODS[name]
      if @interpolation && @fields.one? && !method
        prefix, expression, suffix = @interpolation
        yield :static, @escape ? ERB::Escape.html_escape(prefix) : prefix
        yield :dynamic, @escape ? "::ERB::Escape.html_escape((#{expression}).to_s)" : "(#{expression}).to_s"
        yield :static, (@escape ? ERB::Escape.html_escape(suffix) : suffix) + @quote
        return
      end

      text = if name == 'class' && @shorthand_class
               "::Hamli::AttributeRenderer.merge_classes(#{@shorthand_class.dump}.freeze, (#{value}))"
             elsif method
               "::Hamli::AttributeRenderer.#{method}((#{value}))"
             else
               "(#{value}).to_s"
             end
      yield :dynamic, @escape ? "::ERB::Escape.html_escape(#{text})" : text
      yield :static, @quote
    end

    def renderer
      filename_argument = @filename.nil? || @filename.to_s.empty? ? '' : ", #{@filename.to_s.dump}"
      "::Hamli::AttributeRenderer.new(#{@escape}, #{@quote.dump}, #{@xhtml}#{filename_argument})"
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
      else raise UnsupportedFeatureError.new(node.location, node.class.name, filename: @filename)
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

      source = PipeContinuations.join(node.slice)
      return source unless source.match?(/\\|#[@$]/) || (source.start_with?("'") && source.include?('#{'))

      interpolated_html_value(node)
    end

    def interpolated_html_value(node)
      content = node.content_location
      offset = content.start_byte_offset
      result = +'"'
      node.each_child do |expression|
        result << html_fragment(content.source.text, offset, expression.location.start_byte_offset) << PipeContinuations.join(expression.slice)
        offset = expression.location.end_byte_offset
      end
      result << html_fragment(content.source.text, offset, content.end_byte_offset) << '"'
    end

    def html_fragment(source, first, last)
      PipeContinuations.join(source.byteslice(first...last)).gsub(/\\(.)/, '\1').dump[1...-1]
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

      @hash = hash
      record_pairs(hash.elements) if @fields
      @fields = nil if source.include?("\n") && @fields&.any?
      source
    end

    def record_pairs(pairs)
      if pairs.size == 1
        pair = pairs.first
        return @fields = nil unless literal_pair?(pair)

        return record_pair(pair.key.unescaped, pair.value, nil)
      end

      names = pairs.map do |pair|
        return @fields = nil unless literal_pair?(pair)

        pair.key.unescaped
      end
      return @fields = nil if names.uniq!

      pairs.each_with_index { |pair, index| record_pair(names[index], pair.value, names) }
    end

    def record_pair(name, nested, names)
      prefix = AttributeRenderer::NESTED_PREFIXES[name] if @single_group && nested.is_a?(Prism::HashNode)
      if prefix && !names&.any? { |key| key.start_with?(prefix) }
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

    def recorded?(name)
      @fields.key?(name) || @constants.key?(name)
    end

    def record(name, value, node)
      return unless @fields

      if !AttributeRenderer.valid_name?(name) || recorded?(name) ||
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
      elsif node.is_a?(Prism::HashNode) && AttributeRenderer.nested_name?(name)
        literal = literal_hash(node)
      else
        literal = Literal.value(node)
      end
      method = AttributeRenderer::VALUE_METHODS[name]
      if literal.equal?(Literal::DYNAMIC) || (literal.is_a?(Array) && !method)
        record_field(name, value)
        return
      end

      @constants[name] = method ? AttributeRenderer.public_send(method, literal) : literal
    end
  end
end
