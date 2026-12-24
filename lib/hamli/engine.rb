# frozen_string_literal: true

require 'hamli'
require 'temple'
require 'erb'
require 'erb/escape'
require_relative 'compiler'

module Hamli
  class Engine
    def initialize(options = {})
      @options = options
    end

    def call(source)
      raise ArgumentError, 'Expected template source' unless source.is_a?(String)

      source = source.dup.force_encoding(Encoding::UTF_8) if source.encoding == Encoding::BINARY
      source = source.delete_prefix("\uFEFF") if source.encoding == Encoding::UTF_8
      result = Hamli.parse(source)
      unless result.success?
        error = result.errors.first
        raise ArgumentError, "Line #{error.location.start_line}: #{error.message}"
      end

      expression = Compiler.new(@options).call(result.value)
      generator.new(@options.slice(:buffer, :save_buffer)).call(expression)
    end

    private

    def generator
      @options.fetch(:generator, Temple::Generators::StringBuffer)
    end
  end

  def self.compile(source, **options)
    Engine.new(options).call(source)
  end
end
