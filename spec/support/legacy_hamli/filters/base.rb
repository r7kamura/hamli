# frozen_string_literal: true

require 'temple'

module LegacyHamli
  module Filters
    # Pass-through some expressions which are unknown for Temple.
    class Base < ::Temple::HTML::Filter
      # @param [Boolean] escaped
      # @param [String] code
      # @param [Array] expression
      # @return [Array]
      def on_hamli_control(escaped, code, expression)
        [:hamli, :control, escaped, code, compile(expression)]
      end

      # @param [Boolean] escaped
      # @param [String] code
      # @param [Array] expression
      # @return [Array]
      def on_hamli_output(escaped, code, expression)
        [:hamli, :output, escaped, code, compile(expression)]
      end

      # @param [String] name
      # @param [Array] expression
      # @return [Array]
      def on_hamli_filter(name, expression)
        [:hamli, :filter, name, compile(expression)]
      end

      # @param [Integer] begin_
      # @param [Integer] end_
      # @param [Array] expression
      # @return [Array]
      def on_hamli_position(begin_, end_, expression)
        [:hamli, :position, begin_, end_, compile(expression)]
      end

      # @param [Array] expression
      # @return [Array]
      def on_hamli_text(expression)
        [:hamli, :text, compile(expression)]
      end
    end
  end
end
