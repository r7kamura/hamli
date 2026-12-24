# frozen_string_literal: true

require_relative 'engine'

module Hamli
  Template = Temple::Templates::Tilt.create(Engine, register_as: [:hamli])
end
