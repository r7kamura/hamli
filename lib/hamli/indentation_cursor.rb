# frozen_string_literal: true

module Hamli
  class IndentationCursor
    def initialize(source, scanner, errors)
      @source = source
      @scanner = scanner
      @errors = errors
      @expected_indentation_level = 0
    end

    def seek_nonblank_line
      @scanner.skip_line_break
      @line_level = read_indentation_level
    end

    def lines_finished?
      @line_level.nil? || (@line_level != :invalid && @line_level < @expected_indentation_level)
    end

    def same_level?
      @line_level == @expected_indentation_level
    end

    def child_level?
      @line_level == @expected_indentation_level + 1
    end

    def within_child_level
      @expected_indentation_level += 1
      yield
    ensure
      @expected_indentation_level -= 1
    end

    def reject_line
      start = @scanner.pos
      @scanner.skip_line_content
      @scanner.skip_line_break
      report_unexpected_indentation(start, @scanner.pos)
      seek_nonblank_line
    end

    def current_width
      @line_level * @indentation_unit.to_i
    end

    def child_width
      current_width + @indentation_unit.to_i
    end

    def skip_flat_lines
      parent_width = current_width
      finish = @scanner.pos
      while (whitespace = @scanner.scan_flat_line_indentation)
        spaces = whitespace.bytesize
        break if spaces <= parent_width

        @uses_tabs = whitespace.start_with?("\t") if @uses_tabs.nil?
        @indentation_unit ||= spaces - parent_width
        width = child_width
        break if spaces < width

        first = @scanner.pos - spaces
        expected_prefix = (@uses_tabs ? "\t" : ' ') * width
        report_unexpected_indentation(first, first + width) unless whitespace.start_with?(expected_prefix)
        @scanner.skip_line_content
        finish = @scanner.pos
      end
      @scanner.pos = finish
    end

    private

    def report_unexpected_indentation(first, last)
      @errors << Diagnostic.new(Location.new(@source, first, last), 'unexpected indentation')
    end

    def read_indentation_level
      width = @scanner.read_indentation_width
      return :invalid if width == :mixed
      return width if width.nil? || width.zero?

      tabs = @scanner.tab_at?(@scanner.pos - width)
      @uses_tabs = tabs if @uses_tabs.nil?
      @indentation_unit ||= width
      return :invalid if @uses_tabs != tabs || (width % @indentation_unit).positive?

      width / @indentation_unit
    end
  end
end
