# frozen_string_literal: true

module Hamli
  class Indentation
    def level(width, tabs:)
      @uses_tabs = tabs if @uses_tabs.nil?
      @unit ||= width
      return :invalid if @uses_tabs != tabs || (width % @unit).positive?

      width / @unit
    end

    def width(level)
      level * @unit.to_i
    end

    def flat_prefix(whitespace, parent_width)
      @uses_tabs = whitespace.start_with?("\t") if @uses_tabs.nil?
      @unit ||= whitespace.bytesize - parent_width
      (@uses_tabs ? "\t" : ' ') * (parent_width + @unit)
    end
  end
end
