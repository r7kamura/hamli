# frozen_string_literal: true

module Hamli
  class RailsTemplateHandler
    def call(template, source = nil)
      Hamli.compile(source || template.source, **compile_options(template))
    end

    private

    def compile_options(template)
      options = { rails: true }
      options[:filename] = template.identifier if template.respond_to?(:identifier)
      options[:format] = :xhtml if xml_template?(template)
      options
    end

    def xml_template?(template)
      return false unless template.respond_to?(:type)
      return false if missing_template_format?(template)

      template.type == 'text/xml'
    end

    def missing_template_format?(template)
      template.respond_to?(:format) && template.format.nil?
    end
  end
end
