# frozen_string_literal: true

require 'strscan'

module Hamli
  class Scanner < ::StringScanner
    attr_reader :indentation_level

    def initialize(text)
      super
      skip_byte_order_mark
    end

    def seek_nonblank_line
      skip_line_break
      @indentation_level = read_indentation_level
    end

    def indentation_width
      @indentation_level * @indentation_unit.to_i
    end

    def child_indentation_width
      indentation_width + @indentation_unit.to_i
    end

    def skip_flat_body
      parent_width = indentation_width
      finish = pos
      while skip_line_break
        spaces = skip(/[ \t]*/)
        break if eos?
        next if match?(/[\r\n]/)
        break if spaces <= parent_width

        @uses_tabs = string.getbyte(pos - spaces) == "\t".ord if @uses_tabs.nil?
        @indentation_unit ||= spaces - parent_width
        width = child_indentation_width
        break if spaces < width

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

    def read_indentation_level
      width = read_indentation_width
      return :invalid if width == :mixed
      return width if width.nil? || width.zero?

      tabs = string.getbyte(pos - width) == "\t".ord
      @uses_tabs = tabs if @uses_tabs.nil?
      @indentation_unit ||= width
      return :invalid if @uses_tabs != tabs || (width % @indentation_unit).positive?

      width / @indentation_unit
    end

    def read_indentation_width
      until eos?
        width = skip(/\t+| */)
        return width unless match?(/[ \t\r\n]|\z/)
        return :mixed unless skip(/[ \t]*(?:\r?\n|\r|\z)/)
      end
      nil
    end
  end
end
