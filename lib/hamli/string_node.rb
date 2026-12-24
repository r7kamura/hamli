# frozen_string_literal: true

require_relative 'location'
require_relative 'node'

module Hamli
  class StringNode < Node
    def opening_location
      Location.new(location.source, location.start_offset, location.start_offset + 1)
    end

    def closing_location
      Location.new(location.source, location.end_offset - 1, location.end_offset)
    end

    def content_location
      Location.new(location.source, location.start_offset + 1, location.end_offset - 1)
    end
  end
end
