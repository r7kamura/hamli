# frozen_string_literal: true

module Hamli
  class Railtie < ::Rails::Railtie
    initializer 'hamli.register_template_handler', before: :load_config_initializers do
      require 'hamli/rails' if defined?(::ActionView::Railtie)
    end
  end
end
