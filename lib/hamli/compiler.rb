# frozen_string_literal: true

require 'hamli'
require 'erb'
require 'erb/escape'
require 'prism'

module Hamli
  class Compiler
    OUTPUT_OPERATORS = %w[!= !~ &= &~ = ~].freeze
    SUPPORTED_OPTION_NAMES = %i[
      attr_quote
      autoclose
      buffer
      disable_capture
      escape_attrs
      escape_html
      filename
      format
      rails
      remove_whitespace
      save_buffer
      use_html_safe
    ].freeze
    VOID_ELEMENTS = %w[area base br col embed hr img input link meta param source track wbr].freeze

    def initialize(options = {})
      warn_ignored_options(options)
      @options = options
      @escape = options.fetch(:escape_html, true)
      @autoclose = options.fetch(:autoclose, VOID_ELEMENTS)
      @remove_whitespace = options[:remove_whitespace]
    end

    def call(source)
      raise ::ArgumentError, 'Expected template source' unless source.is_a?(::String)

      compiler_source = CompilerSource.new(source, @options[:filename])
      result = Hamli.parse(compiler_source.normalized)
      raise compiler_source.syntax_error(result.errors.first) unless result.success?

      compile_document(result.document)
    end

    private

    def warn_ignored_options(options)
      ignored_option_names = options.keys - SUPPORTED_OPTION_NAMES
      return if ignored_option_names.empty?

      warn "Hamli: ignoring unknown or unsupported options: #{ignored_option_names.sort_by(&:to_s).map(&:inspect).join(', ')}"
    end

    def compile_document(document)
      @generator = Generator.new(
        buffer: @options[:buffer],
        disable_capture: @options[:disable_capture],
        output: @options[:rails] ? RailsOutput : StringOutput,
        save_buffer: @options[:save_buffer],
        use_html_safe: @options[:use_html_safe]
      )
      visit_body(document.body, suppress_inner_whitespace: false)
      @generator.finish
    end

    def visit_body(nodes, suppress_inner_whitespace:, case_statement: false, trim_end: false, before_branch: false)
      nodes = nodes_for_compilation(nodes, before_branch:, trim_end:)
      return visit_branches(nodes.grep_v(HamlCommentNode), suppress_inner_whitespace:) if case_statement && continuation?(nodes.first)

      trim_end ||= suppress_inner_whitespace && !before_branch
      each_group(nodes) do |index, last|
        node = nodes[index]
        if node.is_a?(ControlNode)
          control_group(nodes, index, last, trim_end:, suppress_inner_whitespace:)
        elsif node.is_a?(OutputNode) && last > index
          output_block(node, nodes[(index + 1)..last], suppress_inner_whitespace:)
        else
          visit(node, suppress_inner_whitespace:)
        end
      end
    end

    def each_group(nodes)
      index = 0
      while index < nodes.size
        last = group_end_index(nodes, index)
        yield index, last
        index = last + 1
      end
    end

    def group_end_index(nodes, index)
      node = nodes[index]
      return index unless node.is_a?(ControlNode) || (node.is_a?(OutputNode) && !node.body.empty?)

      index += 1 while continuation?(nodes[index + 1])
      index
    end

    def control_group(nodes, index, last, trim_end:, suppress_inner_whitespace:)
      @generator.remove_one_pending_newline if trim_before?(nodes[index])
      trim_group_end = trim_group_end?(nodes[index], nodes[last + 1], trim_end:)
      index.upto(last) do |position|
        next_branch = position < last ? nodes[position + 1] : nil
        control(nodes[position], next_branch:, trim_group_end:, suppress_inner_whitespace:)
      end
    end

    def trim_group_end?(node, following_node, trim_end:)
      return false unless node.ruby_source.match?(/\Aif\s/)

      following_node ? trim_before?(following_node) : trim_end
    end

    def nodes_for_compilation(nodes, before_branch:, trim_end:)
      return nodes unless nodes.any?(HamlCommentNode)

      last = nodes.rindex { |node| !node.is_a?(HamlCommentNode) }
      return nodes unless last

      nodes = nodes[0..last] if before_branch || (trim_end && dynamic_line?(nodes[last]))
      nodes.reverse_each.with_object([]) do |node, result|
        result << node unless node.is_a?(HamlCommentNode) && continuation?(result.last)
      end.reverse
    end

    def dynamic_line?(node)
      node = node.body.last while node.is_a?(TagNode)
      node.is_a?(OutputNode) || node.is_a?(InterpolatedTextNode)
    end

    def trim_before?(node)
      node = node.body.first while node.is_a?(ControlNode)
      node.is_a?(TagNode) && (@remove_whitespace || node.outer_whitespace_control?)
    end

    def visit(node, suppress_inner_whitespace:, inline: false)
      case node
      when HamlCommentNode then return @generator.protect_pending_newline
      when TagNode then return tag(node)
      when OutputNode
        unsupported(node) if inline && !node.body.empty? && node.operator.end_with?('~')
        return output_block(node, suppress_inner_whitespace:) unless node.body.empty?

        output(node, inline:)
        return if suppress_inner_whitespace
      when InterpolatedTextNode
        interpolate(node, inline:)
        return if suppress_inner_whitespace
      when TextNode then text_content(node.slice, node.multiline, inline:)
      when HtmlCommentNode then comment(node, suppress_inner_whitespace:)
      when FilterNode then return FilterCompiler.new(@generator, @options[:format], filename: @options[:filename]).call(node)
      when DoctypeNode then return literal(DoctypeCompiler.call(node, @options[:format]).to_s)
      else unsupported(node)
      end
      literal("\n") unless inline
    end

    def comment(node, suppress_inner_whitespace:)
      revealed = node.condition&.start_with?('!')
      literal('<!--')
      literal("[#{conditional_comment_condition(node.condition)}]>") if node.condition
      literal('<!-->') if revealed
      if node.body.empty?
        inline_comment(node)
      else
        element_body(node, suppress_inner_whitespace:)
      end
      literal('<!--') if revealed
      literal('<![endif]') if node.condition
      literal('-->')
    end

    def conditional_comment_condition(condition)
      condition = condition.delete_prefix('!')
      condition =~ /\A\[(\[*[^\[\]]+\]*)\]/ ? Regexp.last_match(1) : condition
    end

    def inline_comment(node)
      literal(' ')
      if node.content
        interpolate(node.content, inline: true, escape_text: true)
      else
        literal(static_comment_text(node.text))
      end
      literal(' ')
    end

    def static_comment_text(text)
      unescaped = Interpolations.unescape(text)
      unescaped == text ? text : ::ERB::Escape.html_escape(unescaped)
    end

    def tag(node)
      outer = @remove_whitespace || node.outer_whitespace_control?
      @generator.remove_one_pending_newline if outer
      element(node)
      literal("\n") unless outer
    end

    def element(node)
      literal("<#{node.name}")
      unless node.attributes.empty?
        AttributeCompiler.new(node.attributes, @options, @generator).each_instruction do |type, value|
          case type
          when :attributes
            @generator.append_attributes(value, node, @options[:filename])
          when :static then literal(value)
          when :code then @generator.append_attribute_assignment(value, line: node.location.start_line)
          when :dynamic then @generator.append_attribute(value, line: node.location.start_line)
          end
        end
      end
      closed = node.self_closing? || (node.body.empty? && @autoclose.any? { |pattern| pattern.is_a?(Regexp) ? pattern.match?(node.name) : pattern == node.name })
      literal(closed && @options[:format] == :xhtml ? ' />' : '>')
      return if closed

      tag_body(node) unless node.body.empty?
      literal("</#{node.name}>")
    end

    def tag_body(node)
      if node.body.first.location.start_line == node.location.end_line
        visit(node.body.first, suppress_inner_whitespace: false, inline: true)
      else
        suppress_inner_whitespace = @remove_whitespace || node.inner_whitespace_control? || %w[pre textarea code].include?(node.name)
        element_body(node, suppress_inner_whitespace:)
      end
    end

    def element_body(node, suppress_inner_whitespace:)
      literal("\n") unless suppress_inner_whitespace
      visit_body(node.body, suppress_inner_whitespace:)
      @generator.remove_one_pending_newline if suppress_inner_whitespace
    end

    def visit_branches(branches, suppress_inner_whitespace:)
      branches.each do |branch|
        unsupported(branch) unless branch.is_a?(ControlNode)
        @generator.append_code(branch.ruby_source, line: branch.location.start_line)
        visit_body(branch.body, suppress_inner_whitespace:)
      end
    end

    def control(node, next_branch:, trim_group_end:, suppress_inner_whitespace:)
      @generator.append_code(node.ruby_source, line: node.location.start_line)
      if next_branch
        visit_body(node.body, suppress_inner_whitespace:, case_statement: node.case_statement?, before_branch: true)
        @generator.remove_one_pending_newline if trim_group_end && next_branch.ruby_source == 'else'
        return
      end

      visit_body(node.body, suppress_inner_whitespace:, case_statement: node.case_statement?, trim_end: trim_group_end)
      @generator.remove_one_pending_newline if trim_group_end || suppress_inner_whitespace
      @generator.append_code('end') unless node.body.empty? && !node.continuation?
    end

    def continuation?(node)
      node.is_a?(ControlNode) && node.continuation?
    end

    def output_block(node, branches = [], suppress_inner_whitespace:)
      unsupported(node) unless OUTPUT_OPERATORS.include?(node.operator) && node.ruby_source.match?(/\bdo\b/)
      variable = "_hamli_block_#{node.location.start_byte_offset}"
      @generator.append_code("#{variable} = #{node.ruby_source}", line: node.location.start_line)
      @generator.capture(variable) do
        visit_body(node.body, suppress_inner_whitespace:)
        visit_branches(branches, suppress_inner_whitespace:)
        @generator.remove_one_pending_newline if suppress_inner_whitespace
      end
      @generator.append_code('end')
      escape = escape_output?(node.operator)
      @generator.append_expression(variable, escape:, preserve: !escape && node.operator.end_with?('~'))
    end

    def output(node, inline:)
      operator = node.operator
      unsupported(node) unless OUTPUT_OPERATORS.include?(operator)
      source = node.ruby_source
      escape = escape_output?(operator)
      preserve = !inline && !escape && operator.end_with?('~') && !string_literal?(source)

      analysis = Literal.analyze(source)
      parsed = analysis.node
      return if !preserve && parsed && static_output(parsed, escape, node.location.start_line)

      @generator.append_expression(
        source,
        escape:,
        preserve:,
        line: node.location.start_line,
        trailing_comment: analysis.trailing_comment
      )
    end

    def string_literal?(source)
      statements = Prism.parse(source).value.statements.body
      return false unless statements.one?

      node = statements.first
      (node.is_a?(Prism::StringNode) || node.is_a?(Prism::InterpolatedStringNode)) && node.opening
    end

    def static_output(parsed, escape, line)
      if parsed.is_a?(Prism::InterpolatedStringNode)
        return escaped_interpolated_output(parsed, line) if escape && @generator.escape_interpolated_string_parts_separately?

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

    def escaped_interpolated_output(node, line)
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

    def text_content(text, multiline, inline:, escape: false, final: true)
      text = text.rstrip if final
      if multiline
        text = PipeContinuations.join(text)
        text = text.delete_suffix('|') if final
        text = text.rstrip if final && inline
      end
      text = Interpolations.unescape(text, before_interpolation: !final)
      literal(escape ? ::ERB::Escape.html_escape(text) : text)
    end

    def interpolate(node, inline: false, escape_text: false)
      source = node.location.source.text
      escape = escape_text || escape_output?(node.operator.to_s)
      offset = Interpolations.each(node.body, node.location.start_byte_offset) do |first, last, part|
        text_content(source.byteslice(first...last), node.multiline, inline:, escape: escape_text, final: false)
        expression = part.content_location.slice
        expression = PipeContinuations.join(expression) if node.multiline
        append_interpolation(expression, escape, part.location.start_line, part.trailing_comment)
      end
      text_content(source.byteslice(offset...node.location.end_byte_offset), node.multiline, inline:, escape: escape_text)
    end

    def append_interpolation(expression, escape, line, trailing_comment)
      if escape && @generator.escape_interpolated_string_parts_separately?
        analysis = Literal.analyze(expression.strip)
        parsed = analysis.node
        return if parsed.is_a?(Prism::InterpolatedStringNode) && escaped_interpolated_output(parsed, line)

        trailing_comment = analysis.trailing_comment if trailing_comment.nil?
      end

      @generator.append_expression(expression, escape:, line:, trailing_comment:)
    end

    def literal(text)
      @generator.append_static(text)
    end

    def unsupported(node)
      raise UnsupportedFeatureError.new(node.location, "#{node.class} #{node.slice.inspect}", filename: @options[:filename])
    end
  end
end
