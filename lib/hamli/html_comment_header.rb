# frozen_string_literal: true

module Hamli
  class HtmlCommentHeader
    CONDITION_PREFIX = %r{\A/\s*#{PipeContinuations::LINE_BREAK}?(!?)\[}
    CONDITION_TRAILER = /\A\s*#{PipeContinuations::LINE_BREAK}?/
    MARKER = %r{\A/\s*#{PipeContinuations::LINE_BREAK}?\s*#{PipeContinuations::LINE_BREAK}?}

    def self.parse(slice)
      prefix = slice.match(CONDITION_PREFIX)
      opening = prefix.end(0) - 1 if prefix
      closing = opening && balanced_bracket_end(slice, opening)
      return [nil, slice.match(MARKER).end(0)] unless closing

      trailer = slice.byteslice(closing..).match(CONDITION_TRAILER).end(0)
      [slice.byteslice(prefix.begin(1)...closing), closing + trailer]
    end

    def self.balanced_bracket_end(slice, opening)
      depth = 0
      offset = opening
      slice.byteslice(opening..).each_char do |char|
        depth += 1 if char == '['
        depth -= 1 if char == ']'
        offset += char.bytesize
        return offset if depth.zero?
      end
      nil
    end

    private_class_method :balanced_bracket_end
  end
end
