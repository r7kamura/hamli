# frozen_string_literal: true

require_relative 'container_node'

module Hamli
  class HtmlCommentNode < ContainerNode
    attr_reader :content

    def initialize(location, body, content = nil)
      @content = content
      super(location, body)
    end

    private

    def each_direct_node(&)
      yield content if content
      super
    end
  end
end
