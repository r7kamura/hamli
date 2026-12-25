# frozen_string_literal: true

require_relative 'ruby_expression_node'

module Hamli
  class InterpolationNode < RubyExpressionNode
    def content_location
      return location.byte_subrange(1..) if variable?

      location.byte_subrange(2...-1)
    end

    private

    def variable?
      !slice.start_with?('#{')
    end
  end
end
