# frozen_string_literal: true

require 'strscan'

module Hamli
  class Scanner < ::StringScanner
    def skip_byte_order_mark
      self.pos = 3 if string.byteslice(0, 3).b == "\xEF\xBB\xBF".b
    end

    def read_indentation
      until eos?
        width = skip(/\t+| */)
        return width unless match?(/[ \t\r\n]|\z/)
        return :mixed unless skip(/[ \t]*(?:\r?\n|\r|\z)/)
      end
      nil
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
  end
end
