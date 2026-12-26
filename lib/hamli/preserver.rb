# frozen_string_literal: true

module Hamli
  module Preserver
    DEFAULT_TAGS = %w[textarea pre code].freeze

    def self.find_and_preserve(input, tags)
      html = String.new(input.to_s)
      names = escaped_tag_names(tags)
      return html if names.empty?

      html.gsub(%r{(<(#{names.join('|')})(?:\s[^>]*)?>)(.*?)(</\2>)}im) do
        opening, _, content, closing = Regexp.last_match.captures
        opening + Helpers.preserve(content) + closing
      end
    end

    def self.call(html)
      html.to_s.gsub(%r{(<(#{DEFAULT_TAGS.join('|')})(?:\s[^>]*)?>)(.*?)(</\2>)}im) do
        opening, _, content, closing = Regexp.last_match.captures
        opening + Helpers.preserve(content) + closing
      end
    end

    def self.escaped_tag_names(tags)
      tags.filter_map do |tag|
        name = tag.to_s
        Regexp.escape(name) unless name.empty?
      end
    end
    private_class_method :escaped_tag_names
  end
end
