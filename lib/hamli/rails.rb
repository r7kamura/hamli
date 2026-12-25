# frozen_string_literal: true

require 'action_view'
require 'hamli'

module Hamli
  class RailsTemplate
    def call(template, source = nil)
      options = { rails: true }
      options[:filename] = template.identifier if template.respond_to?(:identifier)
      Hamli.compile(source || template.source, **options)
    end
  end
end

ActiveSupport.on_load(:action_view) do
  include Hamli::RailsHelpers unless ancestors.any? { |ancestor| ancestor.to_s == 'Haml::RailsHelpers' }
end

ActionView::Template.register_template_handler(:hamli, Hamli::RailsTemplate.new)
