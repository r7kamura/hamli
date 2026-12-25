# frozen_string_literal: true

require_relative 'node'

module Hamli
  class TextNode < Node
    attr_reader :multiline

    def initialize(location, multiline: false)
      @multiline = multiline
      super(location)
    end
  end
end
