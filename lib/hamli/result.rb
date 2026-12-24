# frozen_string_literal: true

module Hamli
  class Result
    attr_reader :value, :errors

    def initialize(value, errors)
      @value = value
      @errors = errors.freeze
      freeze
    end

    def success?
      errors.empty?
    end
  end
end
