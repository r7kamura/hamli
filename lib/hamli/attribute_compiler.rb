# frozen_string_literal: true

require_relative 'attribute_renderer'

module Hamli
  class AttributeCompiler
    def initialize(nodes, options)
      @escape = options.fetch(:escape_attrs, true) != false
      @quote = options.fetch(:attr_quote, '"').to_s
      @xhtml = options[:format] == :xhtml
      @single_group = nodes.one?(AttributesGroupNode)
      @shorthand = {}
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
      @arguments << @reference if @reference
      @shorthand['class'] = @shorthand['class'].join(' ') if @shorthand.key?('class')
    end

    def each_instruction(&)
      if !@fields || @shorthand.keys.intersect?(@fields.keys + @constants.keys)
        groups = @shorthand.empty? ? @arguments : [@shorthand.inspect, *@arguments]
        yield :dynamic, "#{renderer}.render(#{groups.join(', ')})"
        return
      end

      if @fields.size > 1
        parameters = @fields.keys.each_with_index.to_h { |name, index| [name, "_hamli_attribute_#{index}"] }
        arguments = @fields.values.map { |source| "(#{source})" }
        yield :code, "[#{arguments.join(', ')}].then do |#{parameters.values.join(', ')}|"
        emit_fields(parameters, &)
        yield :code, 'end'
      else
        emit_fields(@fields, &)
      end
    end

    private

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
        yield :dynamic, "#{renderer}.format_attribute(#{name.dump}, (#{value}))"
        return
      end

      yield :static, " #{name}=#{@quote}"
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
        hash_argument(node)
      when HtmlAttributesNode
        pairs = node.attributes.map do |attribute|
          value = attribute.value&.slice || 'true'
          record(attribute.name, value, html_literal(value))
          "#{attribute.name.dump} => #{value}"
        end
        "{#{pairs.join(', ')}}"
      else raise NotImplementedError, node.class.name
      end
    end

    def html_literal(value)
      return unless value.start_with?('"', "'") || value.match?(/\A(?:true|false|nil|\d)/)

      parsed = Prism.parse(value)
      parsed.value.statements.body.first if parsed.success?
    end

    def hash_argument(node)
      source = node.slice
      source = source.gsub(/\n[ \t]+/, "\n") if source.include?("\n")
      parsed = Prism.parse(source)
      hash = parsed.value.statements.body.first
      unless parsed.success? && hash.is_a?(Prism::HashNode) && !source.include?("\n")
        @fields = nil
        return parsed.success? ? source : "*[#{source[1...-1]}]"
      end

      names = hash.elements.filter_map { |pair| pair.key.unescaped if literal_pair?(pair) }
      @fields = nil unless names.uniq.size == hash.elements.size
      hash.elements.each { |pair| record_pair(pair) } if @fields
      node.slice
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

    def record(name, value, node)
      return unless @fields

      if !AttributeRenderer.valid_name?(name) || @fields.key?(name) || @constants.key?(name) ||
         value.empty? || value.include?("\n")
        @fields = nil
        return
      end

      literal = literal_value(node) do
        @fields[name] = value
        return
      end
      literal = '' if !literal && %w[class id].include?(name)
      @constants[name] = literal
    end

    def literal_value(node)
      case node
      when Prism::IntegerNode then node.value
      when Prism::TrueNode then true
      when Prism::FalseNode then false
      when Prism::NilNode then nil
      when Prism::StringNode, Prism::SymbolNode
        text = node.unescaped
        text.valid_encoding? && (text.ascii_only? || text.encoding == Encoding::UTF_8) ? text : yield
      else yield
      end
    end
  end
end
