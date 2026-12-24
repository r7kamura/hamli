# frozen_string_literal: true

module Hamli
  module Experimental
    class Source
      attr_reader :text

      def initialize(text)
        @text = text.frozen? ? text : text.dup.freeze
      end

      def line_starts
        @line_starts ||= begin
          starts = [0]
          while (newline = text.byteindex("\n", starts.last))
            starts << (newline + 1)
          end
          starts.freeze
        end
      end
    end

    # Offsets are zero-based bytes, lines one-based, columns zero-based characters.
    Location = Data.define(:source, :start_offset, :end_offset) do
      def slice
        source.text.byteslice(start_offset...end_offset)
      end

      def start_line
        starts = source.line_starts
        starts.bsearch_index { |offset| offset > start_offset } || starts.size
      end

      def start_column
        source.text.byteslice(source.line_starts[start_line - 1]...start_offset).length
      end
    end

    Document = Data.define(:location, :children)
    TagNode = Data.define(:location, :name, :attributes, :children)
    AttributeNode = Data.define(:location, :name, :value)
    OutputNode = Data.define(:location, :children)
    ControlNode = Data.define(:location, :children)
    TextNode = Data.define(:location)
    Diagnostic = Data.define(:location, :message)
    Result = Data.define(:value, :errors) do
      def success?
        errors.empty?
      end
    end
  end
end
