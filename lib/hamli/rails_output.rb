# frozen_string_literal: true

module Hamli
  module RailsOutput
    DEFAULT_BUFFER = '@output_buffer'

    def self.append_prefix(buffer)
      "#{buffer}.safe_concat("
    end

    def self.swap_buffer_on_capture?
      false
    end

    def self.escape_expression(code)
      "::Hamli::RailsSafeHtmlEscaper.call(#{code})"
    end

    def self.escape_interpolated_string_parts_separately?
      true
    end

    def self.initial_value(buffer)
      return 'output_buffer || ActionView::OutputBuffer.new' if buffer == DEFAULT_BUFFER

      'ActionView::OutputBuffer.new'
    end

    def self.preserve_opening_tag_boundary?
      true
    end
  end
end
