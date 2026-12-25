# frozen_string_literal: true

module Hamli
  module Interpolations
    BACKSLASHES_BEFORE_MARKER = /\\+(?=#[{@$])/
    MARKER = /#[{@$]/
    VARIABLE = /#(?:@[A-Za-z_]\w*|\$(?:[A-Za-z_]\w*|0|[1-9]\d*))(?!\w)/
    OPENING = /\#{|#{VARIABLE}/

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
  private_constant :Interpolations
end
