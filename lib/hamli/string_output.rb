# frozen_string_literal: true

module Hamli
  module StringOutput
    DEFAULT_BUFFER = '_buf'

    def self.append_prefix(buffer)
      "#{buffer} << ("
    end

    def self.capture?(options)
      !options[:disable_capture]
    end

    def self.escape_expression(code)
      "::ERB::Util.html_escape(#{code})"
    end

    def self.escape_interpolation_parts?
      false
    end

    def self.initial_value(_buffer)
      nil
    end

    def self.interpolate_attributes?
      false
    end
  end
end
