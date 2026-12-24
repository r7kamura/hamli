# frozen_string_literal: true

require_relative 'attributes_group_node'

module Hamli
  class HtmlAttributesNode < AttributesGroupNode
    attr_reader :attributes

    def initialize(location, attributes)
      @attributes = attributes.freeze
      super(location)
    end

    private

    def each_direct_node(&)
      attributes.each(&)
    end
  end
end
