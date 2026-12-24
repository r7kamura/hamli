# frozen_string_literal: true

require_relative 'hamli/version'
require_relative 'hamli/parser'

module Hamli
  def self.parse(source)
    Parser.new.call(source)
  end
end
