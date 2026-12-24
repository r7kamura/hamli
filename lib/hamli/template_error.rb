# frozen_string_literal: true

module Hamli
  class TemplateError < ArgumentError
    attr_reader :location

    def initialize(diagnostic)
      @location = diagnostic.location
      super("Line #{line}: #{diagnostic.message}")
    end

    def line
      location.start_line
    end
  end
end
