# frozen_string_literal: true

require_relative 'attribute_compiler'
require_relative 'doctype_compiler'
require_relative 'filter_compiler'
require_relative 'generator'
require_relative 'preserver'
require_relative 'unsupported_feature_error'

module Hamli
  class Compiler
    PIPE_CONTINUATION = /\|[ \t]*[\r\n]\s*/
    VOID_ELEMENTS = %w[area base br col embed hr img input link meta param source track wbr].freeze

    def initialize(options = {})
      @options = options
      @escape = options.fetch(:escape_html, true)
      @autoclose = options.fetch(:autoclose, VOID_ELEMENTS)
      @remove_whitespace = options[:remove_whitespace]
    end

    def call(document)
      @generator = Generator.new(**@options.slice(:buffer, :rails, :save_buffer, :use_html_safe))
      visit_body(document.body)
      @generator.finish
    end

    private

    def visit_body(nodes, case_statement: false)
      nodes = nodes.grep_v(HamlCommentNode)
      return visit_branches(nodes) if case_statement && continuation?(nodes.first)

      trim_until = -1
      skip_until = -1
      nodes.each_with_index do |node, index|
        next if index <= skip_until

        if node.is_a?(OutputNode) && !node.body.empty? && continuation?(nodes[index + 1])
          skip_until = index + 1
          skip_until += 1 while continuation?(nodes[skip_until + 1])
          output_block(node, nodes[(index + 1)..skip_until])
        elsif node.is_a?(ControlNode)
          @generator.trim if trim_before?(node)
          if index > trim_until
            last = index
            last += 1 while continuation?(nodes[last + 1])
            trim_until = last if trim_before?(nodes[last + 1])
          end
          control(node, nodes[index + 1], index <= trim_until)
        else
          visit(node)
        end
      end
    end

    def trim_before?(node)
      node = node.body.first while node.is_a?(ControlNode)
      node.is_a?(TagNode) && (@remove_whitespace || node.outer_whitespace_control?)
    end

    def visit(node, inline: false)
      case node
      when TagNode then return tag(node)
      when OutputNode
        return output_block(node) unless node.body.empty?

        output(node, inline:)
      when InterpolatedTextNode then interpolate(node, inline:)
      when TextNode then text_content(node.slice, node.multiline, inline:)
      when HtmlCommentNode then comment(node)
      when FilterNode then return FilterCompiler.new(@generator, @options[:format]).call(node)
      when DoctypeNode then return literal(DoctypeCompiler.call(node, @options[:format]).to_s)
      else unsupported(node)
      end
      literal("\n") unless inline || (@compact && (node.is_a?(OutputNode) || node.is_a?(InterpolatedTextNode)))
    end

    def comment(node)
      text = node.slice.delete_prefix('/').strip
      if text.start_with?('[') && text.end_with?(']')
        literal("<!--#{text}>\n")
        visit_body(node.body)
        literal('<![endif]-->')
      elsif text.empty? && !node.body.empty?
        literal("<!--\n")
        visit_body(node.body)
        literal('-->')
      elsif node.body.empty? && node.content
        literal('<!-- ')
        interpolate(node.content)
        literal(' -->')
      elsif node.body.empty?
        literal("<!-- #{text} -->")
      else
        unsupported(node)
      end
    end

    def tag(node)
      outer = @remove_whitespace || node.outer_whitespace_control?
      @generator.trim if outer
      element(node, @remove_whitespace || node.inner_whitespace_control? || %w[pre textarea code].include?(node.name))
      literal("\n") unless outer
    end

    def element(node, compact)
      literal("<#{node.name}")
      unless node.attributes.empty?
        AttributeCompiler.new(node.attributes, @options).each_instruction do |type, value|
          case type
          when :attributes
            @generator.append_attributes(value, node)
          when :static then literal(value)
          when :code then @generator.append_code(value, line: node.location.start_line)
          when :dynamic then @generator.append_dynamic(value, line: node.location.start_line)
          end
        end
      end
      closed = node.self_closing? || (node.body.empty? && @autoclose.any? { |pattern| pattern.is_a?(Regexp) ? pattern.match?(node.name) : pattern == node.name })
      literal(closed && @options[:format] == :xhtml ? ' />' : '>')
      return if closed

      tag_body(node, compact) unless node.body.empty?
      literal("</#{node.name}>")
    end

    def tag_body(node, compact)
      if node.body.first.location.start_line == node.location.end_line
        visit(node.body.first, inline: true)
      else
        previous = @compact
        @compact = compact
        literal("\n") unless compact
        visit_body(node.body)
        @generator.trim if compact
        @compact = previous
      end
    end

    def visit_branches(branches)
      branches.each do |branch|
        unsupported(branch) unless branch.is_a?(ControlNode)
        @generator.append_code(branch.ruby_source, line: branch.location.start_line)
        visit_body(branch.body)
      end
    end

    def control(node, following, trim_after)
      @generator.append_code(node.ruby_source, line: node.location.start_line)
      visit_body(node.body, case_statement: node.case_statement?)
      @generator.trim if trim_after || (@compact && !node.body.empty? && (!following || continuation?(following)))
      return if continuation?(following)
      return if node.body.empty? && !node.continuation?

      @generator.append_code('end')
    end

    def continuation?(node)
      node.is_a?(ControlNode) && node.continuation?
    end

    def output_block(node, branches = [])
      unsupported(node) unless %w[= != &=].include?(node.operator) && node.ruby_source.match?(/\bdo\b/)
      variable = "_hamli_block_#{node.location.start_byte_offset}"
      @generator.append_code("#{variable} = #{node.ruby_source}", line: node.location.start_line)
      @generator.capture("#{variable}_buffer") do
        visit_body(node.body)
        visit_branches(branches)
      end
      @generator.append_code('end')
      @generator.append_expression(variable, escape: escape_output?(node.operator))
    end

    def output(node, inline:)
      operator = node.operator
      unsupported(node) unless node.body.empty? && %w[= &= != ~ &~ !~].include?(operator)
      source = node.ruby_source
      escape = escape_output?(operator)
      preserve = !inline && !escape && operator.end_with?('~') && !string_literal?(source)

      parsed = Literal.parse(source)
      return if !preserve && parsed && static_output(parsed, escape, node.location.start_line)

      @generator.append_expression(source, escape:, preserve:, line: node.location.start_line)
    end

    def string_literal?(source)
      statements = Prism.parse(source).value.statements.body
      return false unless statements.one?

      node = statements.first
      (node.is_a?(Prism::StringNode) || node.is_a?(Prism::InterpolatedStringNode)) && node.opening
    end

    def static_output(parsed, escape, line)
      if parsed.is_a?(Prism::InterpolatedStringNode)
        return rails_interpolated_output(parsed, line) if escape && @options[:rails]

        parts = Literal.string_parts(parsed)
        return false unless parts
        return interpolated_output(*parts, escape, line) if parts.size == 3

        text = parts.first
      else
        value = Literal.value(parsed)
        return false if value.equal?(Literal::DYNAMIC) || value.is_a?(Array)

        text = value.to_s
      end
      return false if text.empty? || text.match?(/\s\z/)

      literal(escape ? ERB::Util.html_escape(text) : text)
      true
    end

    def rails_interpolated_output(node, line)
      parts = node.parts.map do |part|
        case part
        when ::Prism::StringNode then ::ERB::Escape.html_escape(part.unescaped).inspect
        when ::Prism::EmbeddedStatementsNode then @generator.escape_expression("(#{part.statements&.slice})")
        when ::Prism::EmbeddedVariableNode then @generator.escape_expression(part.variable.slice)
        else return false
        end
      end
      @generator.append_dynamic("[#{parts.join(', ')}].join('')", line:)
    end

    def interpolated_output(prefix, expression, suffix, escape, line)
      return if suffix.match?(/\s\z/)

      literal(escape ? ERB::Escape.html_escape(prefix) : prefix)
      code = "(#{expression}).to_s"
      @generator.append_dynamic(escape ? "::ERB::Escape.html_escape(#{code})" : code, line:)
      literal(escape ? ERB::Escape.html_escape(suffix) : suffix)
    end

    def escape_output?(operator)
      operator.start_with?('&') || (@escape && !operator.start_with?('!'))
    end

    def text_content(text, multiline, inline:, final: true)
      text = text.rstrip if final
      if multiline
        text = text.gsub(PIPE_CONTINUATION, '')
        text = text.delete_suffix('|') if final
        text = text.rstrip if final && inline
      end
      literal(text.gsub('\\#{', '#{'))
    end

    def interpolate(node, inline: false)
      source = node.location.source.text
      offset = node.location.start_byte_offset
      escape = escape_output?(node.operator.to_s)
      node.body.each do |part|
        text_content(source.byteslice(offset...part.location.start_byte_offset), node.multiline, inline:, final: false)
        expression = part.content_location.slice
        expression = expression.gsub(PIPE_CONTINUATION, '') if node.multiline
        @generator.append_expression(expression, escape:, line: part.location.start_line)
        offset = part.location.end_byte_offset
      end
      text_content(source.byteslice(offset...node.location.end_byte_offset), node.multiline, inline:)
    end

    def literal(text)
      @generator.append_static(text)
    end

    def unsupported(node)
      raise UnsupportedFeatureError.new(node.location, "#{node.class} #{node.slice.inspect}")
    end
  end
end
