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

    def character_line_starts
      @character_line_starts ||= build_character_line_starts
    end

    def character_count(slice)
      slice.encoding.ascii_compatible? ? slice.length : slice.bytesize
    end

    private

    def build_character_line_starts
      starts = [0]
      line_starts.each_cons(2) do |first, last|
        starts << (starts.last + character_count(text.byteslice(first...last)))
      end
      starts.freeze
    end

    def build_line_starts
      starts = [0]
      lines = text.encoding.ascii_compatible? && text.valid_encoding? ? text : text.b
      lines = lines.gsub(/\r(?!\n)/, "\n") if lines.match?(/\r(?!\n)/)
      while (newline = lines.byteindex("\n", starts.last))
        starts << (newline + 1)
      end
      starts.freeze
    end
  end
end
