# frozen_string_literal: true

require_relative 'unsupported_feature_error'

module Hamli
  class AttributeRenderer
    NESTED_PREFIXES = { 'aria' => 'aria-', 'data' => 'data-' }.freeze
    VALUE_METHODS = { 'class' => :class_value, 'id' => :id_value }.freeze
    BOOLEAN = %w[
      allowfullscreen async autobuffer autofocus autoplay checked controls default
      defer disabled download formnovalidate hidden inert ismap itemscope loop
      multiple muted novalidate open pubdate readonly required reversed scoped
      seamless selected sortable truespeed typemustmatch
    ].freeze
    BOOLEAN_NAMES = BOOLEAN.to_h { |name| [name, true] }.freeze

    def initialize(escape, quote, xhtml)
      @escape = escape
      @quote = quote
      @xhtml = xhtml
    end

    def self.special?(name)
      nested_name?(name) || BOOLEAN_NAMES.key?(name)
    end

    def self.nested_name?(name)
      NESTED_PREFIXES.key?(name) || name.start_with?('data-', 'aria-')
    end

    def self.valid_name?(name)
      name.match?(/\A#?[-:@.\w]+\z/)
    end

    def self.reference(object, prefix = nil)
      return {} unless object

      base = if object.respond_to?(:haml_object_ref)
               object.haml_object_ref
             else
               object.class.name.gsub('::', '_').gsub(/([a-z\d])([A-Z])/, '\1_\2').downcase
             end
      name = [prefix, base].compact.join('_')
      identifier = object.respond_to?(:to_key) ? object.to_key : object.id
      { class: name, id: [name, identifier || 'new'] }
    end

    def render(*groups, &)
      collect_attributes(groups).sort.map do |name, value|
        format_attribute(name, merged_value(name, value), &)
      end.join
    end

    def collect_attributes(groups)
      attributes = {}
      groups.each do |group|
        raise ArgumentError, 'Expected attributes, got nil' if group.nil?

        group.each do |key, value|
          name = key.to_s
          if NESTED_PREFIXES.key?(name) || VALUE_METHODS.key?(name)
            (attributes[name] ||= []) << value
          else
            attributes[name] = value
          end
        end
      end
      attributes
    end

    def merge_nested_values(values)
      return values.last unless values.size > 1 && values.all?(::Hash)

      collect_attributes(values)
    end

    def self.class_value(value)
      return '' unless value
      return value.to_s unless value.is_a?(Array)

      value.flatten.select(&:itself).map(&:to_s).uniq.join(' ')
    end

    def self.id_value(value)
      return '' unless value
      return value.to_s unless value.is_a?(Array)

      value.flatten.select(&:itself).join('_')
    end

    def merged_value(name, value)
      return merge_nested_values(value) if NESTED_PREFIXES.key?(name)
      return value unless VALUE_METHODS.key?(name)

      value.reduce(nil) { |previous, current| merge(name, previous, current) }
    end

    def self.merge_classes(previous, value)
      if value.instance_of?(::String) && !previous.empty? && !value.empty? && !value.match?(/\s/) && !previous.match?(/\s/)
        return previous == value ? previous : "#{previous} #{value}"
      end

      combine_classes(previous, value)
    end

    def self.combine_classes(previous, value)
      [previous, value].flatten.select(&:itself).map(&:to_s).flat_map(&:split).uniq.join(' ')
    end

    def merge(name, previous, value)
      case name
      when 'class'
        return self.class.class_value(value) unless previous

        self.class.combine_classes(previous, value)
      when 'id' then self.class.id_value([previous, value])
      else value
      end
    end

    def format_attribute(name, value, &)
      raise ArgumentError, 'Invalid attribute name' unless self.class.valid_name?(name)

      format_valid_attribute(name, value, &)
    end

    def format_valid_attribute(name, value, &)
      if self.class.special?(name)
        return nested_attributes(name, value, &) if value.is_a?(Hash)
        return '' if value.nil? || value == false
        return " #{name}" if value == true && !@xhtml

        value = name if value == true
      end
      raise UnsupportedFeatureError.new(yield, 'Nested attributes') if value.is_a?(Hash)

      text = @escape ? ERB::Escape.html_escape(value.to_s) : value.to_s
      " #{name}=#{@quote}#{text}#{@quote}"
    end

    def nested_attributes(name, attributes, &)
      @parents ||= {}.compare_by_identity
      return '' if @parents.key?(attributes)

      @parents[attributes] = true
      result = attributes.sort_by { |key, _| key.to_s }.map do |key, value|
        format_attribute("#{name}-#{key.to_s.tr('_', '-')}", value, &)
      end.join
      @parents.delete(attributes)
      result
    end
  end
end
