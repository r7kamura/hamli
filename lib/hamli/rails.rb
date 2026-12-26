# frozen_string_literal: true

require 'action_view'
require 'hamli'

module Hamli
  ::ActiveSupport.on_load(:action_view) do
    include RailsHelpers unless ancestors.any? { |ancestor| ancestor.to_s == 'Haml::RailsHelpers' }
  end
end

ActionView::Template.register_template_handler(:haml, Hamli::RailsTemplateHandler.new)

if defined?(ActionView::DependencyTracker::RubyTracker)
  ActionView::DependencyTracker.register_tracker(
    :haml,
    ActionView::DependencyTracker::RubyTracker
  )
end
