# frozen_string_literal: true

module Hamli
  class HtmlCommentNode < ContainerNode
    attr_reader :condition, :content, :text

    def initialize(location, body, content = nil, condition: nil, text: location.slice.delete_prefix('/'), multiline: false)
      @condition = condition && PipeContinuations.join(condition).freeze
      @content = content
      @text = self.class.normalize_text(text, multiline).freeze
      super(location, body)
    end

    def self.normalize_text(text, multiline)
      (multiline ? PipeContinuations.join(text.rstrip.delete_suffix('|')) : text).strip
    end

    private

    def each_direct_node(&)
      yield content if content
      super
    end
  end
end
