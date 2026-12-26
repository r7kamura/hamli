# frozen_string_literal: true

module Hamli
  class RailsTemplateHandler
    def call(template, source = nil)
      options = { rails: true }
      options[:filename] = template.identifier if template.respond_to?(:identifier)
      Hamli.compile(source || template.source, **options)
    end
  end
end
