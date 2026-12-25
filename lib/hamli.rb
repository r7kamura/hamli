# frozen_string_literal: true

require_relative 'hamli/version'
require_relative 'hamli/parser'

module Hamli
  autoload :Compiler, 'hamli/compiler'
  autoload :TemplateError, 'hamli/template_error'
  autoload :UnsupportedFeatureError, 'hamli/unsupported_feature_error'

  def self.compile(source, **options)
    Compiler.new(options).call(source)
  end

  def self.parse(source)
    Parser.new.call(source)
  end
end
