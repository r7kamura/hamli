# frozen_string_literal: true

require_relative 'node'

module Hamli
  class RubyExpressionNode < Node
    alias content_location location
  end
end
