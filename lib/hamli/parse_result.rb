# frozen_string_literal: true

module Hamli
  class ParseResult
    attr_reader :document, :errors

    def initialize(errors:, document: nil)
      @document = document
      @errors = errors.freeze
      freeze
    end

    def success?
      errors.empty?
    end
  end
end
