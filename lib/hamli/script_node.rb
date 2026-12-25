# frozen_string_literal: true

require_relative 'container_node'
require_relative 'location'

module Hamli
  class ScriptNode < ContainerNode
    alias content_location location

    def initialize(location, body, operator_offset, operator_length, joined_source)
      @operator_offset = operator_offset
      @operator_length = operator_length
      @joined_source = joined_source&.freeze
      super(location, body)
    end

    def ruby_source
      @joined_source || slice.rstrip
    end

    def operator
      location.source.text.byteslice(@operator_offset, @operator_length)
    end

    def operator_location
      Location.new(location.source, @operator_offset, @operator_offset + @operator_length)
    end
  end
end
