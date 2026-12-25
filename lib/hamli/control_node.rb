# frozen_string_literal: true

require 'prism'

module Hamli
  class ControlNode < ScriptNode
    ASSIGNMENTS = ['%=', '&&=', '&=', '**=', '*=', '+=', '-=', '/=', '<<=', '=', '>>=', '^=', '|=', '||='].freeze
    CONTINUATIONS = %i[KEYWORD_ELSE KEYWORD_ELSIF KEYWORD_ENSURE KEYWORD_IN KEYWORD_RESCUE KEYWORD_WHEN].freeze

    def case_statement?
      source = ruby_source
      return false unless source.include?('case')

      previous = nil
      ::Prism.lex(source).value.each do |token,|
        return previous.nil? || ASSIGNMENTS.include?(previous.value) if token.type == :KEYWORD_CASE

        previous = token
      end
      false
    end

    def continuation?
      self.class.continuation?(ruby_source)
    end

    def self.continuation?(source)
      return false unless source.match?(/\A(?:else|elsif|ensure|in|rescue|when)\b/)

      CONTINUATIONS.include?(::Prism.lex(source).value.first.first.type)
    end
  end
end
