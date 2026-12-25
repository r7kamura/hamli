# frozen_string_literal: true

require_relative 'node'

module Hamli
  class TextNode < Node
    attr_reader :multiline, :operator_location

    def initialize(location, operator_location = nil, multiline: false)
      @multiline = multiline
      @operator_location = operator_location
      super(location)
    end

    def operator
      operator_location&.slice
    end
  end
end
