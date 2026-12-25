# frozen_string_literal: true

require_relative 'ruby_expression_node'

module Hamli
  class InterpolationNode < RubyExpressionNode
    def content_location
      location.byte_subrange(2...-1)
    end
  end
end
