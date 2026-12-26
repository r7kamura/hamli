# frozen_string_literal: true

module Hamli
  module RailsOutput
    DEFAULT_BUFFER = '@output_buffer'

    def self.append_prefix(buffer)
      "#{buffer}.safe_concat("
    end

    def self.capture?(_options)
      false
    end

    def self.escape_expression(code)
      "::Hamli::SafeHtmlEscaper.call(#{code})"
    end

    def self.escape_interpolation_parts?
      true
    end

    def self.initial_value(buffer)
      return 'output_buffer || ActionView::OutputBuffer.new' if buffer == DEFAULT_BUFFER

      'ActionView::OutputBuffer.new'
    end

    def self.interpolate_attributes?
      true
    end
  end
end
