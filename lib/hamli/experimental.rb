# frozen_string_literal: true

require_relative 'experimental/parser'

module Hamli
  def self.parse(source)
    Experimental::Parser.new.call(source)
  end
end
