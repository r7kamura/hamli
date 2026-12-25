# frozen_string_literal: true

module Hamli
  module Interpolations
    ESCAPED_MARKER = /\\#(?=[{@$])/
    VARIABLE = /#(?:@[A-Za-z_]\w*|\$(?:[A-Za-z_]\w*|0|[1-9]\d*))(?!\w)/
    OPENING = /\#{|#{VARIABLE}/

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
