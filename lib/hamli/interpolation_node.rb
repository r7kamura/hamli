# frozen_string_literal: true

module Hamli
  class InterpolationNode < RubyExpressionNode
    attr_reader :trailing_comment

    def initialize(location, trailing_comment: nil)
      @trailing_comment = trailing_comment
      super(location)
    end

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
