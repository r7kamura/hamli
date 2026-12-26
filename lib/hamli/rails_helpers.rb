# frozen_string_literal: true

require 'hamli/rails_safe_html_escaper'

module Hamli
  module RailsHelpers
    def capture_haml(...)
      capture(...)
    end

    def find_and_preserve(input = nil, tags = Preserver::DEFAULT_TAGS, &block)
      if block
        tags = input || tags
        input = capture_haml(&block)
      end
      Preserver.find_and_preserve(input, tags)
    end

    def precede(prefix, &)
      surround(prefix, '', &)
    end

    def preserve(input = nil, &block)
      Helpers.preserve(RailsSafeHtmlEscaper.call(block ? capture_haml(&block) : input)).html_safe
    end

    def succeed(suffix, &)
      surround('', suffix, &)
    end

    def surround(prefix, suffix = prefix, &)
      content = capture_haml(&).chomp
      prefix = escape_once(prefix) unless prefix.html_safe?
      suffix = escape_once(suffix) unless suffix.html_safe?
      "#{prefix}#{content}#{suffix}\n".html_safe
    end
  end
end
