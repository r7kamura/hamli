# frozen_string_literal: true

require_relative 'container_node'

module Hamli
  class TagNode < ContainerNode
    attr_reader :name, :attributes, :self_closing_location, :whitespace_control_location

    def initialize(location, name, attributes, body, self_closing_location, whitespace_control_location)
      @name = name.freeze
      @attributes = attributes.freeze
      @self_closing_location = self_closing_location
      @whitespace_control_location = whitespace_control_location
      super(location, body)
    end

    def inner_whitespace_control?
      !!whitespace_control_location&.slice&.include?('<')
    end

    def outer_whitespace_control?
      !!whitespace_control_location&.slice&.include?('>')
    end

    def self_closing?
      !self_closing_location.nil?
    end

    def name_location
      return if implicit?

      location.byte_subrange(1...(1 + name.bytesize))
    end

    def operator_location
      return if implicit?

      location.byte_subrange(0...1)
    end

    def implicit?
      attributes.first&.location&.start_byte_offset == location.start_byte_offset
    end

    private

    def each_direct_node(&)
      attributes.each(&)
      super
    end
  end
end
