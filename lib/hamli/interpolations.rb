# frozen_string_literal: true

module Hamli
  module Interpolations
    BACKSLASHES_BEFORE_MARKER = /\\+(?=#[{@$])/
    MARKER = /#[{@$]/
    VARIABLE = /#(?:@[A-Za-z_]\w*|\$(?:[A-Za-z_]\w*|0|[1-9]\d*))(?!\w)/
    OPENING = /\#{|#{VARIABLE}/

    def self.parse(span, errors:, text: span.slice)
      nodes = []
      offset = 0
      while (opening = text.byteindex(Interpolations::OPENING, offset))
        if escaped?(text, opening)
          offset = opening + 2
          next
        end

        length, trailing_comment = RubyScanner.interpolation_scan(text, opening)
        unless length
          errors << Diagnostic.new(span.byte_subrange(opening..), 'unclosed interpolation')
          break
        end

        offset = opening + length
        nodes << InterpolationNode.new(
          span.byte_subrange(opening...offset),
          trailing_comment:
        )
      end
      nodes.freeze
    end

    def self.escaped?(text, opening)
      backslashes = 0
      backslashes += 1 while opening > backslashes && text.getbyte(opening - backslashes - 1) == '\\'.ord
      backslashes.odd?
    end
    private_class_method :escaped?

    def self.unescape(text, before_interpolation: false)
      text = text.gsub(BACKSLASHES_BEFORE_MARKER) { |backslashes| halve(backslashes) }
      before_interpolation ? text.sub(/\\+\z/) { |backslashes| halve(backslashes) } : text
    end

    def self.halve(backslashes)
      backslashes[0, backslashes.size / 2]
    end
    private_class_method :halve

    def self.each(parts, offset)
      parts.each do |part|
        yield offset, part.location.start_byte_offset, part
        offset = part.location.end_byte_offset
      end
      offset
    end
  end
end
