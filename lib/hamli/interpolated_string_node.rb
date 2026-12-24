# frozen_string_literal: true

require_relative 'string_node'

module Hamli
  class InterpolatedStringNode < StringNode
    def initialize(location, expressions)
      @expressions = expressions.freeze
      super(location)
    end

    private

    def each_direct_node(&)
      @expressions.each(&)
    end
  end
end
