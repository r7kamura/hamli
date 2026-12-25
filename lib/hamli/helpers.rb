# frozen_string_literal: true

module Hamli
  module Helpers
    def self.preserve(input)
      input.to_s.chomp.gsub("\n", '&#x000A;').delete("\r")
    end

    def preserve(input)
      Helpers.preserve(input)
    end
  end
end
