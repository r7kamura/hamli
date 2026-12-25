# frozen_string_literal: true

module Hamli
  module Preserver
    DEFAULT_TAGS = %w[textarea pre code].freeze

    def self.find_and_preserve(input, tags)
      names = Regexp.union(tags.reject(&:empty?))
      String.new(input.to_s).gsub(%r{(<(#{names})(?:\s[^>]*)?>)(.*?)(</\2>)}im) do
        opening, _, content, closing = Regexp.last_match.captures
        opening + Helpers.preserve(content) + closing
      end
    end

    def self.call(html)
      html.to_s.gsub(%r{(<(pre|textarea)(?:\s[^>]*)?>)(.*?)(</\2>)}im) do
        opening, _, content, closing = Regexp.last_match.captures
        opening + content.chomp.delete("\r").gsub("\n", '&#x000A;') + closing
      end
    end
  end
end
