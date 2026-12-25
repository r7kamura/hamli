# frozen_string_literal: true

require 'tilt'
require 'hamli'

module Hamli
  class Template < ::Tilt::Template
    def prepare
      settings = options.dup
      metadata[:mime_type] = settings.delete(:mime_type) || 'text/html'
      if settings.key?(:outvar)
        settings[:buffer] = settings.delete(:outvar)
        settings[:save_buffer] = true
      end
      settings[:filename] ||= file
      @source = Hamli.compile(data, **settings)
    end

    def precompiled_template(_locals = {})
      @source
    end

    def evaluate(scope, locals, &)
      extend_scope_with_helpers(scope)
      super
    end

    private

    def extend_scope_with_helpers(scope)
      scope.extend(Hamli::Helpers) unless scope.respond_to?(:preserve, true)
    rescue FrozenError, TypeError, NoMethodError
      nil
    end
  end
end

Tilt.register(Hamli::Template, 'hamli')
