# frozen_string_literal: true

module Hamli
  class TemplateError < ArgumentError
    attr_reader :filename, :location

    def initialize(diagnostic, filename: nil)
      @location = diagnostic.location
      @filename = filename.to_s unless filename.nil? || filename.to_s.empty?
      super(@filename ? "#{@filename}:#{line}: #{diagnostic.message}" : "Line #{line}: #{diagnostic.message}")
    end

    def line
      location.start_line
    end
  end
end
