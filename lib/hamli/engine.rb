# frozen_string_literal: true

require 'hamli'
require 'erb'
require 'erb/escape'
require_relative 'compiler'
require_relative 'template_error'

module Hamli
  class Engine
    def initialize(options = {})
      @options = options
    end

    def call(source)
      raise ArgumentError, 'Expected template source' unless source.is_a?(String)

      source = source.dup.force_encoding(Encoding::UTF_8) if source.encoding == Encoding::BINARY
      source = source.delete_prefix("\uFEFF") if source.encoding == Encoding::UTF_8
      parse_result = Hamli.parse(source)
      raise TemplateError, parse_result.errors.first unless parse_result.success?

      Compiler.new(@options).call(parse_result.document)
    end
  end

  def self.compile(source, **options)
    Engine.new(options).call(source)
  end
end
