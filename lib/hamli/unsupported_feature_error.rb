# frozen_string_literal: true

module Hamli
  class UnsupportedFeatureError < ::StandardError
    attr_reader :location

    def initialize(location, message)
      @location = location
      super("Line #{line}: #{message}")
    end

    def line
      location.start_line
    end
  end
end
