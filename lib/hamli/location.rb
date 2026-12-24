# frozen_string_literal: true

module Hamli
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
end
