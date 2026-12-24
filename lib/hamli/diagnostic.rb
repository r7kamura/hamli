# frozen_string_literal: true

module Hamli
  class Diagnostic
    attr_reader :location, :message

    def initialize(location, message)
      @location = location
      @message = message.freeze
      freeze
    end
  end
end
