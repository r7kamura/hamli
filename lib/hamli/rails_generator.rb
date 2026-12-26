# frozen_string_literal: true

module Hamli
  class RailsGenerator < Generator
    def capture(_variable)
      yield
    end

    def escape_interpolation_parts?
      true
    end

    def escape_expression(code)
      return super if @escape_all

      "::Hamli::SafeHtmlEscaper.call(#{code})"
    end

    private

    def initialize_buffer(options)
      buffer = options[:buffer] || '@output_buffer'
      start_buffer_assignment(buffer, "#{buffer}.safe_concat(")
      @source << 'output_buffer || ' if buffer == '@output_buffer'
      @source << 'ActionView::OutputBuffer.new; '
      @state = :output
    end

    def interpolate_attributes?
      true
    end
  end
end
