# frozen_string_literal: true

require_relative 'container_node'

module Hamli
  class FilterNode < ContainerNode
    attr_reader :body_indentation, :name

    def initialize(location, name, expressions, body_indentation: nil)
      @body_indentation = body_indentation
      @name = name.freeze
      super(location, expressions.freeze)
    end

    def name_location
      start = location.start_byte_offset + 1
      Location.new(location.source, start, start + name.bytesize)
    end
  end
end
