# frozen_string_literal: true

module Hamli
  class FilterNode < ContainerNode
    attr_reader :body_indentation, :indentation, :name

    def initialize(location, name, expressions, body_indentation: nil, indentation: location.start_byte_column)
      @indentation = indentation
      @body_indentation = body_indentation
      @name = name.freeze
      super(location, expressions.freeze)
    end

    def name_location
      location.byte_subrange(1...(1 + name.bytesize))
    end
  end
end
