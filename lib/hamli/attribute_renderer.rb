# frozen_string_literal: true

require 'erb/escape'

module Hamli
  # rubocop:disable Naming/BlockForwarding, Style/ArgumentsForwarding -- Ruby 3.3.0 rejects anonymous block forwarding inside a block.
  class AttributeRenderer
    CACHE_LIMIT = 8
    INVALID_ASCII_NAME_CHARACTER = %r{[\x00-\x20\x7f"'>/=]}
    INVALID_NAME_CHARACTER = %r{[\p{Cc}\p{Noncharacter_Code_Point} "'>/=]}
    NESTED_PREFIXES = { 'aria' => 'aria-', 'data' => 'data-' }.freeze
    VALUE_METHODS = { 'class' => :class_value, 'id' => :id_value }.freeze
    MERGE_METHODS = { 'class' => :merge_classes, 'id' => :merge_ids }.freeze
    BOOLEAN = %w[
      allowfullscreen async autobuffer autofocus autoplay checked controls default
      defer disabled download formnovalidate hidden inert ismap itemscope loop
      multiple muted novalidate open pubdate readonly required reversed scoped
      seamless selected sortable truespeed typemustmatch
    ].freeze
    BOOLEAN_NAMES = BOOLEAN.to_h { |name| [name, true] }.freeze

    MERGED_NAMES = NESTED_PREFIXES.merge(VALUE_METHODS).freeze
    SPECIAL_NAMES = BOOLEAN_NAMES.merge(NESTED_PREFIXES).freeze

    def initialize(escape, quote, xhtml)
      @escape = escape
      @quote = quote
      @xhtml = xhtml
    end

    DEFAULT = new(true, '"', false).freeze

    def self.special?(name)
      SPECIAL_NAMES.key?(name) || name.start_with?('data-', 'aria-')
    end

    def self.nested_name?(name)
      NESTED_PREFIXES.key?(name) || name.start_with?('data-', 'aria-')
    end

    def self.valid_name?(name)
      return false if name.empty?

      if name.ascii_only?
        !name.match?(INVALID_ASCII_NAME_CHARACTER)
      else
        name = name.dup.force_encoding(::Encoding::UTF_8) if name.encoding == ::Encoding::BINARY
        name.valid_encoding? && !name.match?(INVALID_NAME_CHARACTER)
      end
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

    def render(*groups, &block)
      render_cached({}, *groups, &block)
    end

    def render_cached(special_names, *groups, &block)
      attributes = collect_attributes(groups)
      attributes.keys.sort!.map! do |name|
        value = merged_value(name, attributes[name])
        special = special_names[name]
        if special.nil?
          special = special_after_validation?(name)
          special_names[name] = special if special_names.size < CACHE_LIMIT
        end
        format_valid_attribute(name, value, special, &block)
      end.join
    end

    def collect_attributes(groups)
      attributes = {}
      groups.each do |group|
        raise ArgumentError, 'Expected attributes, got nil' if group.nil?

        group.each do |key, value|
          name = key.is_a?(::Symbol) ? key.name : key.to_s
          if MERGED_NAMES.key?(name)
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
      case name
      when 'aria', 'data' then merge_nested_values(value)
      when 'class', 'id' then value.reduce(nil) { |previous, current| merge(name, previous, current) }
      else value
      end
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

    def self.merge_ids(previous, value)
      id_value([previous, value])
    end

    def merge(name, previous, value)
      case name
      when 'class'
        return self.class.class_value(value) unless previous

        self.class.combine_classes(previous, value)
      when 'id' then self.class.merge_ids(previous, value)
      else value
      end
    end

    def special_after_validation?(name)
      raise ArgumentError, 'Invalid attribute name' unless self.class.valid_name?(name)

      self.class.special?(name)
    end

    def format_valid_attribute(name, value, special = self.class.special?(name), &block)
      if special
        return nested_attributes(name, value, &block) if value.is_a?(Hash)
        return '' if value.nil? || value == false
        return " #{name}" if value == true && !@xhtml

        value = name if value == true
      end
      raise yield if value.is_a?(Hash)

      text = @escape ? ERB::Escape.html_escape(value.to_s) : value.to_s
      " #{name}=#{@quote}#{text}#{@quote}"
    end

    def nested_attributes(name, attributes, &block)
      flattened = {}
      flatten_attributes(attributes).each do |key, value|
        if key.nil?
          flattened[name] = value
        else
          flattened["#{name}-#{normalize_key(key)}"] = value
        end
      end
      flattened.sort.map { |key, value| format_valid_attribute(key, value, special_after_validation?(key), &block) }.join
    end

    def flatten_attributes(attributes, parents = {}.compare_by_identity)
      flattened = {}
      return flattened if parents.key?(attributes)

      parents[attributes] = true
      attributes.each do |key, value|
        next if value.equal?(attributes)

        if value.is_a?(::Hash)
          flatten_attributes(value, parents).each do |nested_key, nested_value|
            if nested_key.nil?
              flattened[key] = nested_value
            else
              flattened["#{key}-#{normalize_key(nested_key)}"] = nested_value
            end
          end
        elsif value
          flattened[key] = value
        end
      end
      parents.delete(attributes)
      flattened
    end

    def normalize_key(key)
      key = key.is_a?(::Symbol) ? key.name : key.to_s
      key.include?('_') ? key.tr('_', '-') : key
    end
  end
  # rubocop:enable Naming/BlockForwarding, Style/ArgumentsForwarding
end
