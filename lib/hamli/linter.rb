# frozen_string_literal: true

require_relative '../hamli'

module Hamli
  class Linter
    class Finding
      attr_reader :rule, :location, :replacement, :first_id

      def initialize(rule, location, replacement, first_id)
        @rule = rule
        @location = location
        @replacement = replacement
        @first_id = first_id
      end
    end

    class IdDuplicate
      def initialize
        @seen = {}
      end

      def check(id)
        first = @seen[id.value] ||= id.location
        return if first.equal?(id.location)

        Finding.new('id-duplicate', id.location, nil, first)
      end
    end

    class IdOrder
      def check(tag, id)
        attributes = tag.attributes.grep(AttributeNode)
        return if attributes.last == id

        span = Location.new(tag.location.source, id.location.start_offset, attributes.last.location.end_offset)
        suffix = span.slice.delete_prefix(id.slice)
        Finding.new('id-order', span, suffix + id.slice, nil)
      end
    end

    class ScriptSpaceAfter
      def check(node)
        marker = node.operator_location
        return unless marker.end_offset == node.content_location.start_offset
        return if node.slice.start_with?("\t")

        Finding.new('script-space-after', marker, "#{marker.slice} ", nil)
      end
    end

    class TagImplicitDiv
      def check(tag)
        return unless tag.name == 'div' && !tag.implicit? && tag.attributes.first.is_a?(AttributeNode)

        span = Location.new(tag.location.source, tag.operator_location.start_offset, tag.name_location.end_offset)

        Finding.new('tag-implicit-div', span, '', nil)
      end
    end

    class Report
      attr_reader :findings, :errors, :corrected

      def initialize(findings, errors, corrected)
        @findings = findings
        @errors = errors
        @corrected = corrected
      end
    end

    def call(text)
      parsed = Hamli.parse(text)
      @findings = []
      @duplicates = IdDuplicate.new
      @order = IdOrder.new
      @space = ScriptSpaceAfter.new
      @div = TagImplicitDiv.new
      @invalid = parsed.errors.to_h { |error| [error.location.start_line, true] }
      parsed.value.each_descendant(type: OutputNode) do |output|
        @findings << @space.check(output) unless @invalid[output.location.start_line]
      end
      visit(parsed.value, true)
      @findings.compact!
      @findings.sort_by! { |finding| finding.location.start_offset }
      Report.new(@findings, parsed.errors, parsed.success? ? correct(text) : text)
    end

    private

    def visit(parent, unconditional)
      parent.body.each do |node|
        next if !@invalid.empty? && @invalid[node.location.start_line]

        case node
        when TagNode
          @findings << @div.check(node)
          ids = node.attributes.grep(AttributeNode).select { |attribute| attribute.name == :id }
          if ids.one?
            @findings << @order.check(node, ids.first)
            @findings << @duplicates.check(ids.first) if unconditional
          end
          visit(node, unconditional)
        when HtmlCommentNode, ControlNode, OutputNode
          visit(node, false)
        end
      end
    end

    def correct(text)
      result = text.dup
      boundary = text.bytesize
      @findings.reverse_each do |finding|
        next unless finding.replacement

        span = finding.location
        raise 'overlapping edits' if span.end_offset > boundary

        result.bytesplice(span.start_offset...span.end_offset, finding.replacement)
        boundary = span.start_offset
      end
      result
    end
  end
end
