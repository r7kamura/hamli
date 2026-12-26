# frozen_string_literal: true

require 'hamli/tilt'

module TemplateRendering
  def render(source, **locals)
    Hamli::Template.new { source }.render(Object.new, locals)
  end
end
