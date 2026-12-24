# frozen_string_literal: true

require_relative 'node'

module Hamli
  class ContainerNode < Node
    attr_reader :body

    def initialize(location, body)
      @body = body
      super(location)
    end

    private

    def each_direct_node(&)
      body.each(&)
    end
  end
end
