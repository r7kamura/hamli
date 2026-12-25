# frozen_string_literal: true

require_relative 'container_node'

module Hamli
  class FilterNode < ContainerNode
    attr_reader :name

    def initialize(location, name, expressions)
      @name = name.freeze
      super(location, expressions.freeze)
    end

    def name_location
      start = location.start_byte_offset + 1
      Location.new(location.source, start, start + name.bytesize)
    end
  end
end
