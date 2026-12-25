# frozen_string_literal: true

require 'action_view'
require 'hamli'

module Hamli
  class RailsTemplate
    def call(template, source = nil)
      Hamli.compile(source || template.source, rails: true)
    end
  end
end

ActiveSupport.on_load(:action_view) do
  include Hamli::RailsHelpers
end

ActionView::Template.register_template_handler(:hamli, Hamli::RailsTemplate.new)
