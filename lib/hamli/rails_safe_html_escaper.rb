# frozen_string_literal: true

require 'erb/escape'

module Hamli
  module RailsSafeHtmlEscaper
    def self.call(value)
      text = value.to_s
      text.html_safe? ? text : ::ERB::Escape.html_escape(text)
    end
  end
end
