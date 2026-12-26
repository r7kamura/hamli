# frozen_string_literal: true

module Hamli
  class Indentation
    def initialize(source, scanner, errors)
      @source = source
      @scanner = scanner
      @errors = errors
      @body_level = 0
    end

    def seek_nonblank_line
      @scanner.skip_line_break
      @line_level = read_indentation_level
    end

    def body_finished?
      @line_level.nil? || (@line_level != :invalid && @line_level < @body_level)
    end

    def same_level?
      @line_level == @body_level
    end

    def child_level?
      @line_level == @body_level + 1
    end

    def within_child_body
      @body_level += 1
      yield
    ensure
      @body_level -= 1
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

    def skip_flat_body
      parent_width = current_width
      finish = @scanner.pos
      while @scanner.skip_line_break
        spaces = @scanner.skip(/[ \t]*/)
        break if @scanner.eos?
        next if @scanner.match?(/[\r\n]/)
        break if spaces <= parent_width

        @uses_tabs = @scanner.string.getbyte(@scanner.pos - spaces) == "\t".ord if @uses_tabs.nil?
        @indentation_unit ||= spaces - parent_width
        width = child_width
        break if spaces < width

        first = @scanner.pos - spaces
        prefix = @scanner.string.byteslice(first, width)
        report_unexpected_indentation(first, first + width) unless prefix == (@uses_tabs ? "\t" : ' ') * width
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
      width = read_indentation_width
      return :invalid if width == :mixed
      return width if width.nil? || width.zero?

      tabs = @scanner.string.getbyte(@scanner.pos - width) == "\t".ord
      @uses_tabs = tabs if @uses_tabs.nil?
      @indentation_unit ||= width
      return :invalid if @uses_tabs != tabs || (width % @indentation_unit).positive?

      width / @indentation_unit
    end

    def read_indentation_width
      until @scanner.eos?
        width = @scanner.skip(/\t+| */)
        return width unless @scanner.match?(/[ \t\r\n]|\z/)
        return :mixed unless @scanner.skip(/[ \t]*(?:\r?\n|\r|\z)/)
      end
      nil
    end
  end
end
