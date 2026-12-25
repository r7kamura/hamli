# frozen_string_literal: true

module Hamli
  class FilterNode < ContainerNode
    INTERPOLATING_FILTERS = %w[cdata coffee coffeescript css escaped javascript less markdown plain preserve sass scss].freeze
    private_constant :INTERPOLATING_FILTERS

    attr_reader :body_indentation, :indentation, :name

    def self.supports_interpolation?(name)
      INTERPOLATING_FILTERS.include?(name)
    end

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
