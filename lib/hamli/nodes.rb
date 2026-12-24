# frozen_string_literal: true

module Hamli
  class Source
    attr_reader :text

    def initialize(text)
      @text = text.frozen? ? text : text.dup.freeze
    end

    def line_starts
      @line_starts ||= build_line_starts
    end

    private

    def build_line_starts
      starts = [0]
      lines = @text.match?(/\r(?!\n)/) ? @text.gsub(/\r(?!\n)/, "\n") : @text
      while (newline = lines.byteindex("\n", starts.last))
        starts << (newline + 1)
      end
      starts.freeze
    end
  end

  # Offsets are zero-based bytes, lines one-based, columns zero-based characters.
  class Location
    attr_reader :source, :start_offset, :end_offset

    def initialize(source, start_offset, end_offset)
      @source = source
      @start_offset = start_offset
      @end_offset = end_offset
      freeze
    end

    def slice
      source.text.byteslice(start_offset...end_offset)
    end

    def length
      end_offset - start_offset
    end

    def start_line
      line_at(start_offset)
    end

    def start_column
      column_at(start_offset)
    end

    def end_line
      line_at(end_offset)
    end

    def end_column
      column_at(end_offset)
    end

    private

    def line_at(offset)
      starts = source.line_starts
      starts.bsearch_index { |start| start > offset } || starts.size
    end

    def column_at(offset)
      source.text.byteslice(source.line_starts[line_at(offset) - 1]...offset).length
    end
  end

  class Node
    attr_reader :location

    def initialize(location)
      @location = location
      freeze
    end

    def slice
      location.slice
    end

    def children
      each_child.to_a
    end

    def each_child(type: Node)
      return enum_for(__method__, type: type) unless block_given?

      each_direct_node { |child| yield child if child.is_a?(type) }
      self
    end

    # Visit matching descendants through non-matching ancestors, in source order.
    def each_descendant(type: Node, &block)
      return enum_for(__method__, type: type) unless block

      each_direct_node do |child|
        yield child if child.is_a?(type)
        child.each_descendant(type: type, &block)
      end
      self
    end

    private

    def each_direct_node; end
  end

  class ContainerNode < Node
    attr_reader :body

    def initialize(location, body)
      @body = body
      super(location)
    end

    private

    def each_direct_node(&)
      body.each(&)
    end
  end

  class Document < ContainerNode
  end

  class HamlCommentNode < Node
  end

  class FilterNode < ContainerNode
    attr_reader :name

    def initialize(location, name, expressions)
      @name = name.freeze
      super(location, expressions.freeze)
    end
  end

  class HtmlCommentNode < ContainerNode
  end

  class DoctypeNode < Node
  end

  class TagNode < ContainerNode
    attr_reader :name, :attributes, :self_closing_location, :whitespace_control_location

    def initialize(location, name, attributes, body, self_closing_location, whitespace_control_location)
      @name = name.freeze
      @attributes = attributes.freeze
      @self_closing_location = self_closing_location
      @whitespace_control_location = whitespace_control_location
      super(location, body)
    end

    def self_closing?
      !self_closing_location.nil?
    end

    def name_location
      return if implicit?

      start = location.start_offset + 1
      Location.new(location.source, start, start + name.bytesize)
    end

    def operator_location
      return if implicit?

      Location.new(location.source, location.start_offset, location.start_offset + 1)
    end

    def implicit?
      attributes.first&.location&.start_offset == location.start_offset
    end

    private

    def each_direct_node(&)
      attributes.each(&)
      super
    end
  end

  class AttributesGroupNode < Node
    def content_location
      Location.new(location.source, location.start_offset + 1, location.end_offset - 1)
    end
  end

  class HashAttributesNode < AttributesGroupNode
  end

  class ObjectReferenceNode < AttributesGroupNode
  end

  class RubyExpressionNode < Node
    alias content_location location
  end

  class HtmlAttributesNode < AttributesGroupNode
    attr_reader :attributes

    def initialize(location, attributes)
      @attributes = attributes.freeze
      super(location)
    end

    private

    def each_direct_node(&)
      attributes.each(&)
    end
  end

  class HtmlAttributeNode < Node
    attr_reader :name_location, :operator_location, :value

    def initialize(name_location, operator_location, value)
      @name_location = name_location
      @operator_location = operator_location
      @value = value
      super(value ? Location.new(name_location.source, name_location.start_offset, value.location.end_offset) : name_location)
    end

    def name
      name_location.slice
    end

    private

    def each_direct_node
      yield value if value
    end
  end

  class StringNode < Node
    def opening_location
      Location.new(location.source, location.start_offset, location.start_offset + 1)
    end

    def closing_location
      Location.new(location.source, location.end_offset - 1, location.end_offset)
    end

    def content_location
      Location.new(location.source, location.start_offset + 1, location.end_offset - 1)
    end
  end

  class InterpolatedStringNode < StringNode
    def initialize(location, expressions)
      @expressions = expressions.freeze
      super(location)
    end

    private

    def each_direct_node(&)
      @expressions.each(&)
    end
  end

  class ShorthandAttributeNode < Node
    attr_reader :value

    def initialize(location, value)
      @value = value.freeze
      super(location)
    end
  end

  class ClassNode < ShorthandAttributeNode
  end

  class IdNode < ShorthandAttributeNode
  end

  class ScriptNode < ContainerNode
    alias content_location location

    def initialize(location, body, operator_offset, operator_length, joined_source)
      @operator_offset = operator_offset
      @operator_length = operator_length
      @joined_source = joined_source&.freeze
      super(location, body)
    end

    def ruby_source
      @joined_source || slice.rstrip
    end

    def operator_location
      Location.new(location.source, @operator_offset, @operator_offset + @operator_length)
    end
  end

  class OutputNode < ScriptNode
  end

  class ControlNode < ScriptNode
  end

  class InterpolatedTextNode < ContainerNode
  end

  class InterpolationNode < RubyExpressionNode
    def content_location
      Location.new(location.source, location.start_offset + 2, location.end_offset - 1)
    end
  end

  class TextNode < Node
  end

  class Diagnostic
    attr_reader :location, :message

    def initialize(location, message)
      @location = location
      @message = message.freeze
      freeze
    end
  end

  class Result
    attr_reader :value, :errors

    def initialize(value, errors)
      @value = value
      @errors = errors.freeze
      freeze
    end

    def success?
      errors.empty?
    end
  end
end
