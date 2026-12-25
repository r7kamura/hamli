# frozen_string_literal: true

require_relative 'location'
require_relative 'node'

module Hamli
  class AttributesGroupNode < Node
    def content_location
      Location.new(location.source, location.start_byte_offset + 1, location.end_byte_offset - 1)
    end
  end
end
