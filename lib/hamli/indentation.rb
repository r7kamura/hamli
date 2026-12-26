# frozen_string_literal: true

module Hamli
  class Indentation
    def initialize(source, scanner, errors)
      @source = source
      @scanner = scanner
      @errors = errors
    end

    # Always advance. Leave a sibling or ancestor for its enclosing body.
    def seek_child_level
      child_level = @scanner.indentation_level + 1
      @scanner.seek_nonblank_line
      child_level if @scanner.indentation_level == child_level
    end

    # The caller consumes a logical line, including any children.
    def each_line(expected_indentation_level:)
      while (current_indentation_level = @scanner.indentation_level)
        if current_indentation_level == expected_indentation_level
          yield
        elsif current_indentation_level == :invalid || current_indentation_level > expected_indentation_level
          reject_indentation
        else
          break
        end
      end
    end

    private

    def reject_indentation
      start = @scanner.pos
      @scanner.skip_line_content
      @scanner.skip_line_break
      span = Location.new(@source, start, @scanner.pos)
      @errors << Diagnostic.new(span, 'unexpected indentation')
      @scanner.seek_nonblank_line
    end
  end
end
