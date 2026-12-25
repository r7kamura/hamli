# frozen_string_literal: true

require_relative 'node'

module Hamli
  class AttributesGroupNode < Node
    def content_location
      location.byte_subrange(1...-1)
    end
  end
end
