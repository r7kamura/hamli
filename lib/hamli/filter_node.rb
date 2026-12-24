# frozen_string_literal: true

require_relative 'container_node'

module Hamli
  class FilterNode < ContainerNode
    attr_reader :name

    def initialize(location, name, expressions)
      @name = name.freeze
      super(location, expressions.freeze)
    end
  end
end
