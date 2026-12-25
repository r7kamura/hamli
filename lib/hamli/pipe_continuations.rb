# frozen_string_literal: true

module Hamli
  class PipeContinuations
    LINE_BREAK = /\|[ \t]*[\r\n]\s*/

    def self.candidate?(source)
      source.match?(LINE_BREAK)
    end

    def self.join(source)
      source.gsub(LINE_BREAK, '')
    end

    def self.marker?(line)
      line.end_with?(' |') && !line.match?(/do\s*\|[^|]*\s\|\z/)
    end

    def initialize(text)
      @text = text
      @ranges = find_ranges
    end

    def masked_text
      @masked_text ||= replace(0, @text.bytesize) { |range| ' ' * range.size }
    end

    def join(location)
      replace(location.start_byte_offset, location.end_byte_offset) { '' }
    end

    private

    def find_ranges
      ranges = []
      marker = nil
      each_line do |offset, line|
        content = line.strip
        next if content.empty?

        continued = self.class.marker?(content)
        ranges << (marker...(continued ? offset + line.bytesize - line.lstrip.bytesize : offset - 1)) if marker
        marker = (offset + line.rstrip.bytesize - 1 if continued)
      end
      ranges << (marker...(marker + 1)) if marker
      ranges
    end

    def each_line
      offset = 0
      @text.split(/(?<=\n)|(?<=\r)(?!\n)/).each do |line|
        yield offset, line
        offset += line.bytesize
      end
    end

    def ranges_between(first, last)
      index = @ranges.bsearch_index { |range| range.begin >= first } || @ranges.size
      @ranges[index..].take_while { |range| range.begin < last }
    end

    def replace(first, last)
      result = +''
      ranges_between(first, last).each do |range|
        result << @text.byteslice(first...range.begin) << yield(range)
        first = range.end
      end
      result << @text.byteslice(first...last)
    end
  end
  private_constant :PipeContinuations
end
