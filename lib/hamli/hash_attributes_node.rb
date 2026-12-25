# frozen_string_literal: true

require_relative 'attributes_group_node'

module Hamli
  class HashAttributesNode < AttributesGroupNode
    def initialize(location, joined_source = nil)
      @joined_source = joined_source&.freeze
      super(location)
    end

    def ruby_source
      @joined_source || slice
    end
  end
end
