# frozen_string_literal: true

require_relative 'location'
require_relative 'node'

module Hamli
  class HtmlAttributeNode < Node
    attr_reader :name_location, :operator_location, :value

    def initialize(name_location, operator_location, value)
      @name_location = name_location
      @operator_location = operator_location
      @value = value
      super(value ? Location.new(name_location.source, name_location.start_byte_offset, value.location.end_byte_offset) : name_location)
    end

    def name
      name_location.slice
    end

    private

    def each_direct_node
      yield value if value
    end
  end
end
