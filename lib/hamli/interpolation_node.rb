# frozen_string_literal: true

require_relative 'location'
require_relative 'ruby_expression_node'

module Hamli
  class InterpolationNode < RubyExpressionNode
    def content_location
      Location.new(location.source, location.start_byte_offset + 2, location.end_byte_offset - 1)
    end
  end
end
