# frozen_string_literal: true

require_relative 'container_node'

module Hamli
  class InterpolatedTextNode < ContainerNode
    attr_reader :multiline, :operator_location

    def initialize(location, body, operator_location = nil, multiline: false)
      @multiline = multiline
      @operator_location = operator_location
      super(location, body)
    end

    def operator
      operator_location&.slice
    end
  end
end
