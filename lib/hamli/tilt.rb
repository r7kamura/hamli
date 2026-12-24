# frozen_string_literal: true

require 'tilt'
require_relative 'engine'

module Hamli
  class Template < ::Tilt::Template
    def prepare
      settings = options.dup
      metadata[:mime_type] = settings.delete(:mime_type) || 'text/html'
      if settings.key?(:outvar)
        settings[:buffer] = settings.delete(:outvar)
        settings[:save_buffer] = true
      end
      @source = Hamli.compile(data, **settings)
    end

    def precompiled_template(_locals = {})
      @source
    end
  end
end

Tilt.register(Hamli::Template, 'hamli')
