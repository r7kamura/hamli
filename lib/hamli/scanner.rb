# frozen_string_literal: true

require 'strscan'

module Hamli
  class Scanner < ::StringScanner
    def initialize(text)
      super
      skip_byte_order_mark
    end

    def skip_line_break
      skip(/\r?\n|\r/)
    end

    def scan_line_content
      scan(/[^\r\n]*/)
    end

    def skip_line_content
      skip(/[^\r\n]*/)
    end

    def end_of_line?
      match?(/[\r\n]|\z/)
    end

    def skip_pipe_continuations
      loop { break unless next_script_line(pipe_only: true) }
    end

    def skip_closing_pipe
      start = pos
      return unless after_space?(start) && skip(/\|[ \t]*(?=[\r\n]|\z)/)

      self.pos = start if next_script_line(pipe_only: true)
    end

    def after_space?(offset)
      string.getbyte(offset - 1) == ' '.ord
    end

    def next_script_line(pipe_only: false)
      position = pos
      while skip_line_break
        line = scan_line_content.strip
        next if line.empty?
        return line unless pipe_only && !PipeContinuations.marker?(line)

        break
      end
      self.pos = position
      nil
    end

    private

    def skip_byte_order_mark
      byte_order_mark = "\xEF\xBB\xBF".b
      self.pos = byte_order_mark.bytesize if string.byteslice(0, byte_order_mark.bytesize).b == byte_order_mark
    end
  end
end
