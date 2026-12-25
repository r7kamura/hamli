# frozen_string_literal: true

module Hamli
  module Interpolations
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
