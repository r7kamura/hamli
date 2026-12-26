# frozen_string_literal: true

module Hamli
  module StringOutput
    DEFAULT_BUFFER = '_buf'

    def self.append_prefix(buffer)
      "#{buffer} << ("
    end

    def self.swap_buffer_on_capture?
      true
    end

    def self.escape_expression(code)
      "::ERB::Util.html_escape(#{code})"
    end

    def self.escape_interpolated_string_parts_separately?
      false
    end

    def self.initial_value(_buffer)
      nil
    end

    def self.preserve_opening_tag_boundary?
      false
    end
  end
end
