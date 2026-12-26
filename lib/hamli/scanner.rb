# frozen_string_literal: true

require 'strscan'

module Hamli
  class Scanner < ::StringScanner
    def initialize(text)
      super
      @indentation = Indentation.new
      @expected_indentation_level = 0
      skip_byte_order_mark
    end

    def seek_nonblank_line
      skip_line_break
      @current_indentation_level = read_indentation_level
    end

    def lines_finished?
      @current_indentation_level.nil? || (@current_indentation_level != :invalid && @current_indentation_level < @expected_indentation_level)
    end

    def at_expected_indentation?
      @current_indentation_level == @expected_indentation_level
    end

    def at_child_indentation?
      @current_indentation_level == @expected_indentation_level + 1
    end

    def with_child_indentation
      @expected_indentation_level += 1
      yield
    ensure
      @expected_indentation_level -= 1
    end

    def indentation_width
      @indentation.width(@current_indentation_level)
    end

    def child_indentation_width
      @indentation.width(@current_indentation_level + 1)
    end

    def skip_flat_lines
      parent_width = indentation_width
      finish = pos
      while (whitespace = scan_flat_line_indentation)
        break if whitespace.bytesize <= parent_width

        prefix = @indentation.flat_prefix(whitespace, parent_width)
        break if whitespace.bytesize < prefix.bytesize

        first = pos - whitespace.bytesize
        yield first, first + prefix.bytesize unless whitespace.start_with?(prefix)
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

    def read_indentation_level
      width = read_indentation_width
      return :invalid if width == :mixed
      return width if width.nil? || width.zero?

      @indentation.level(width, tabs: tab_at?(pos - width))
    end

    def read_indentation_width
      until eos?
        width = skip(/\t+| */)
        return width unless match?(/[ \t\r\n]|\z/)
        return :mixed unless skip(/[ \t]*(?:\r?\n|\r|\z)/)
      end
      nil
    end

    def tab_at?(byte_offset)
      string.getbyte(byte_offset) == "\t".ord
    end

    # Flat blocks may contain significant whitespace after the required prefix.
    def scan_flat_line_indentation
      while skip_line_break
        whitespace = scan(/[ \t]*/)
        return nil if eos?
        return whitespace unless end_of_line?
      end
      nil
    end

    def skip_byte_order_mark
      byte_order_mark = "\xEF\xBB\xBF".b
      self.pos = byte_order_mark.bytesize if string.byteslice(0, byte_order_mark.bytesize).b == byte_order_mark
    end
  end
end
