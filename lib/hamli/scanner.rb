# frozen_string_literal: true

require 'strscan'

module Hamli
  class Scanner < ::StringScanner
    attr_reader :depth

    def initialize(text)
      super
      skip_byte_order_mark
    end

    def seek_nonblank_line
      skip_line_break
      @depth = read_depth
    end

    def indentation
      @depth * @indentation_width.to_i
    end

    def child_indentation
      indentation + @indentation_width.to_i
    end

    def skip_flat_body
      indent = indentation
      finish = pos
      while skip_line_break
        spaces = skip(/[ \t]*/)
        break if eos?
        next if match?(/[\r\n]/)
        break if spaces <= indent

        @uses_tabs = string.getbyte(pos - spaces) == "\t".ord if @uses_tabs.nil?
        @indentation_width ||= spaces - indent
        break if spaces < indent + @indentation_width

        width = child_indentation
        first = pos - spaces
        prefix = string.byteslice(first, width)
        yield first, first + width unless prefix == (@uses_tabs ? "\t" : ' ') * width
        skip_line_content
        finish = pos
      end
      self.pos = finish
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

    def read_depth
      width = read_indentation
      return :invalid if width == :mixed
      return width if width.nil? || width.zero?

      tabs = string.getbyte(pos - width) == "\t".ord
      @uses_tabs = tabs if @uses_tabs.nil?
      @indentation_width ||= width
      return :invalid if @uses_tabs != tabs || (width % @indentation_width).positive?

      width / @indentation_width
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
