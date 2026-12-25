# frozen_string_literal: true

require 'strscan'

module Hamli
  class Scanner < ::StringScanner
    attr_reader :depth

    def initialize(text)
      super
      skip_byte_order_mark
    end

    def advance_to_next_line
      skip_line_break
      @depth = read_depth
    end

    def indentation
      @depth * @unit.to_i
    end

    def child_indentation
      indentation + @unit.to_i
    end

    def skip_flat_body
      indent = indentation
      finish = pos
      while skip_line_break
        spaces = skip(/[ \t]*/)
        break if eos?
        next if match?(/[\r\n]/)
        break if spaces <= indent

        @tabs = string.getbyte(pos - spaces) == 9 if @tabs.nil?
        @unit ||= spaces - indent
        break if spaces < indent + @unit

        width = indent + @unit
        first = pos - spaces
        prefix = string.byteslice(first, width)
        yield first, first + width unless prefix == (@tabs ? "\t" : ' ') * width
        skip_line_content
        finish = pos
      end
      self.pos = finish
    end

    def skip_line_break
      skip(/\r?\n|\r/)
    end

    def skip_line_content
      skip(/[^\r\n]*/)
    end

    def end_of_line?
      match?(/[\r\n]|\z/)
    end

    def skip_closing_pipe
      start = pos
      return unless after_space?(start) && skip(/\|[ \t]*(?=[\r\n]|\z)/)

      self.pos = start if next_script_line(pipe_only: true)
    end

    def after_space?(offset)
      string.getbyte(offset - 1) == 32
    end

    def next_script_line(pipe_only: false)
      position = pos
      while skip_line_break
        line = scan(/[^\r\n]*/).strip
        next if line.empty?
        return line unless pipe_only && !PipeContinuations.marker?(line)

        break
      end
      self.pos = position
      nil
    end

    private

    def skip_byte_order_mark
      self.pos = 3 if string.byteslice(0, 3).b == "\xEF\xBB\xBF".b
    end

    def read_depth
      width = read_indentation
      return :invalid if width == :mixed
      return width if width.nil? || width.zero?

      tabs = string.getbyte(pos - width) == 9
      @tabs = tabs if @tabs.nil?
      @unit ||= width
      return :invalid if @tabs != tabs || (width % @unit).positive?

      width / @unit
    end

    def read_indentation
      until eos?
        width = skip(/\t+| */)
        return width unless match?(/[ \t\r\n]|\z/)
        return :mixed unless skip(/[ \t]*(?:\r?\n|\r|\z)/)
      end
      nil
    end
  end
end
