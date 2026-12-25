# frozen_string_literal: true

module Hamli
  module Preserver
    def self.call(html)
      html.to_s.gsub(%r{(<(pre|textarea)(?:\s[^>]*)?>)(.*?)(</\2>)}im) do
        opening, _, content, closing = Regexp.last_match.captures
        opening + content.chomp.delete("\r").gsub("\n", '&#x000A;') + closing
      end
    end
  end
end
