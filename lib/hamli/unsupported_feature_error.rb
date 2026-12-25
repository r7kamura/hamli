# frozen_string_literal: true

module Hamli
  class UnsupportedFeatureError < ::StandardError
    attr_reader :filename, :location

    def initialize(location, message, filename: nil)
      @location = location
      @filename = filename.to_s unless filename.nil? || filename.to_s.empty?
      super(@filename ? "#{@filename}:#{line}: #{message}" : "Line #{line}: #{message}")
    end

    def line
      location.start_line
    end
  end
end
