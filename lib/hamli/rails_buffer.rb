# frozen_string_literal: true

module Hamli
  module RailsBuffer
    def self.initializer(buffer)
      buffer == '@output_buffer' ? 'output_buffer || ActionView::OutputBuffer.new' : 'ActionView::OutputBuffer.new'
    end

    OPTIONS = {
      append: '.safe_concat(',
      buffer: '@output_buffer',
      capture: false,
      escape_interpolation_parts: true,
      escaper: '::Hamli::SafeHtmlEscaper.call',
      initializer: method(:initializer),
      interpolate_attributes: true
    }.freeze
  end
end
