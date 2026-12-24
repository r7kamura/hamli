# frozen_string_literal: true

require 'strscan'

module LegacyHamli
  module Filters
    class Interpolation < Base
      # @param [String] name
      # @param [Array] expression
      # @return [Array] S-expression.
      def on_hamli_filter(name, expression)
        name == 'ruby' ? [:hamli, :filter, name, expression] : super
      end

      # @param [Integer] begin_
      # @param [Integer] end_
      # @return [Array] S-expression.
      def on_hamli_interpolate(begin_, _end_, string)
        block = [:multi]
        scanner = ::StringScanner.new(string)
        until scanner.eos?
          charpos = scanner.charpos
          if (value = scanner.scan('\#{'))
            block << [:static, value]
          elsif scanner.scan(/#\{((?>[^{}]|(\{(?>[^{}]|\g<1>)*\}))*)\}/)
            code = scanner[1]
            begin2 = begin_ + charpos + 2
            # In Haml, the inner braces of #{{...}} belong to the Ruby expression.
            block << [:hamli, :position, begin2, begin2 + code.length, [:hamli, :output, false, code, [:multi]]]
          elsif (value = scanner.scan(/([#\\]?[^#\\]*([#\\][^\\\#{][^#\\]*)*)/)) # rubocop:disable Lint/DuplicateBranch
            block << [:static, value]
          end
        end
        block
      end
    end
  end
end
