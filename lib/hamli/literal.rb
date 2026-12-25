# frozen_string_literal: true

require 'prism'

module Hamli
  module Literal
    DYNAMIC = Object.new.freeze

    def self.parse(source)
      return unless source.match?(/\A(?:["':\d]|-\d|true\b|false\b|nil\b)/)
      return if source.include?("\n")

      result = Prism.parse(source)
      body = result.value.statements.body
      body.first if result.success? && body.one? && body.first.slice == source
    end

    def self.value(node)
      case node
      when Prism::IntegerNode then node.value
      when Prism::TrueNode then true
      when Prism::FalseNode then false
      when Prism::NilNode then nil
      when Prism::StringNode, Prism::SymbolNode
        text = node.unescaped
        text.valid_encoding? && (text.ascii_only? || text.encoding == Encoding::UTF_8) ? text : DYNAMIC
      when Prism::ArrayNode
        node.elements.map do |element|
          item = value(element)
          return DYNAMIC if item.equal?(DYNAMIC)

          item
        end
      when Prism::InterpolatedStringNode
        parts = string_parts(node)
        parts&.one? ? parts.first : DYNAMIC
      else DYNAMIC
      end
    end

    # Splitting multiple dynamic expressions could change their evaluation order.
    def self.string_parts(node)
      return unless node.is_a?(Prism::InterpolatedStringNode)
      return if node.slice.include?("\n")

      parts = [+'']
      parts if append_string(parts, node)
    end

    def self.append_string(parts, node)
      node.parts.all? do |part|
        if part.is_a?(Prism::EmbeddedStatementsNode)
          statements = part.statements&.body
          next false unless statements&.one?

          part = statements.first
        end
        append_part(parts, part)
      end
    end
    private_class_method :append_string

    def self.append_part(parts, node)
      return append_string(parts, node) if node.is_a?(Prism::InterpolatedStringNode)

      if node.is_a?(Prism::CallNode) && node.variable_call?
        return false unless parts.one?

        parts.push(node.slice, +'')
      else
        item = value(node)
        return false if item.equal?(DYNAMIC) || item.is_a?(Array)

        parts.last << item.to_s
      end
    end
    private_class_method :append_part
  end
end
