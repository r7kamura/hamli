# frozen_string_literal: true

module Hamli
  class ShorthandAttributeNode < Node
    attr_reader :value

    def initialize(location, value)
      @value = value.freeze
      super(location)
    end
  end
end
