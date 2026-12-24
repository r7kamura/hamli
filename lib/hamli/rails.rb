# frozen_string_literal: true

require 'action_view'
require_relative 'engine'

module Hamli
  class RailsTemplate
    def call(template, source = nil)
      Hamli.compile(source || template.source, generator: Temple::Generators::RailsOutputBuffer)
    end
  end
end

ActionView::Template.register_template_handler(:hamli, Hamli::RailsTemplate.new)
