# frozen_string_literal: true

require_relative 'attributes'

module Hamli
  class Compiler
    VOID_ELEMENTS = %w[area base br col embed hr img input link meta param source track wbr].freeze

    def initialize(options = {})
      @options = options
      @escape = options.fetch(:escape_html, true)
      @autoclose = options.fetch(:autoclose, VOID_ELEMENTS)
      @remove_whitespace = options[:remove_whitespace]
    end

    def call(document)
      @line = 1
      @instructions = [:multi]
      visit_body(document.body)
      @instructions
    end

    private

    def visit_body(nodes)
      trim_until = -1
      nodes.each_with_index do |node, index|
        if node.is_a?(ControlNode)
          trim if trim_before?(node)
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
      node.is_a?(TagNode) && (@remove_whitespace || node.whitespace_control_location&.slice&.include?('>'))
    end

    def visit(node, inline: false)
      @location = node.location
      case node
      when TagNode then return tag(node)
      when OutputNode
        return output_block(node) unless node.body.empty?

        output(node)
      when InterpolatedTextNode then interpolate(node)
      when TextNode then literal(node.slice.rstrip.gsub('\\#{', '#{'))
      when HamlCommentNode then return
      when HtmlCommentNode then comment(node)
      when FilterNode then return filter(node)
      when DoctypeNode then return doctype(node)
      else unsupported(node)
      end
      literal("\n") unless inline || (@compact && (node.is_a?(OutputNode) || node.is_a?(InterpolatedTextNode)))
    end

    def doctype(node)
      format = @options[:format]
      type = node.slice.delete_prefix('!!!').strip.downcase
      return if type.start_with?('xml') && format != :xhtml

      if type.empty? || (format != :xhtml && type.match?(/\A[\d.]+\z/))
        type = %i[html4 xhtml].include?(format) ? 'transitional' : 'html'
      end
      html = Temple::HTML::Fast.new(format: format == :xhtml ? :xhtml : :html, attr_quote: "'")
      literal(html.call([:html, :doctype, type]).last)
      literal("\n")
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

    def filter(node)
      case node.name
      when 'ruby'
        emit(:code, node.slice.lines.drop(1).join, line: node.location.start_line + 1)
      when 'cdata', 'css', 'plain', 'javascript', 'escaped', 'preserve'
        filter_content(node)
      else unsupported(node)
      end
    end

    def filter_wrapper(name)
      case name
      when 'cdata' then ["<![CDATA[\n", '    ', "]]>\n"]
      when 'javascript'
        return ["<script>\n", '  ', "</script>\n"] unless @options[:format] == :xhtml

        ["<script type='text/javascript'>\n  //<![CDATA[\n", '    ', "  //]]>\n</script>\n"]
      when 'css'
        return ["<style>\n", '  ', "</style>\n"] unless @options[:format] == :xhtml

        ["<style type='text/css'>\n  /*<![CDATA[*/\n", '    ', "  /*]]>*/\n</style>\n"]
      else ['', '', '']
      end
    end

    def filter_content(node)
      lines = node.slice.gsub("\r\n", "\n").lines.drop(1)
      indentation = lines.reject { |line| line.strip.empty? }.map { |line| line[/\A\s*/].size }.min || 0
      opening, padding, closing = filter_wrapper(node.name)
      literal(opening)
      expressions = node.body.group_by { |part| part.location.start_line }
      lines << '' if lines.empty? && !opening.empty?
      lines.each_with_index do |line, index|
        literal(padding)
        parts = expressions.fetch(node.location.start_line + index + 1, [])
        filter_line(node, line[indentation..].to_s.chomp, parts)
      end
      literal(closing)
      literal("\n") if node.name == 'preserve' || (node.name == 'plain' && !node.body.empty?)
    end

    def filter_line(node, text, parts)
      escaped = node.name == 'escaped'
      parts.each do |part|
        prefix, separator, text = text.partition(part.slice)
        unsupported(node) if separator.empty? || !part.is_a?(InterpolationNode)
        literal(escaped ? ERB::Util.html_escape(prefix) : prefix)
        expression(part.content_location.slice, escape: escaped, line: part.location.start_line)
      end
      literal(escaped ? ERB::Util.html_escape(text) : text)
      literal(node.name == 'preserve' ? '&#x000A;' : "\n")
    end

    def trim
      instruction = @instructions.last
      instruction.last.rstrip! if instruction.is_a?(Array) && instruction.first == :static
    end

    def tag(node)
      control = node.whitespace_control_location&.slice.to_s
      outer = @remove_whitespace || control.include?('>')
      trim if outer
      element(node, @remove_whitespace || control.include?('<') || %w[pre textarea code].include?(node.name))
      literal("\n") unless outer
    end

    def element(node, compact)
      literal("<#{node.name}")
      unless node.attributes.empty?
        Attributes.new(node.attributes, @options).each_instruction do |type, value|
          type == :static ? literal(value) : emit(type, value)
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
        trim if compact
        @compact = previous
      end
    end

    def control(node, following, trim_after)
      @location = node.location
      emit(:code, node.ruby_source)
      if node.ruby_source.match?(/(?:\A|=\s*)case\b/) && continuation?(node.body.first)
        node.body.each do |branch|
          emit(:code, branch.ruby_source, line: branch.location.start_line)
          visit_body(branch.body)
        end
      else
        visit_body(node.body)
      end
      trim if trim_after || (@compact && !node.body.empty? && (!following || continuation?(following)))
      return if continuation?(following)
      return if node.body.empty? && !continuation?(node)

      @instructions << [:code, 'end']
    end

    def continuation?(node)
      node.is_a?(ControlNode) && node.ruby_source.match?(/\A(?:else|elsif|when|rescue|ensure|in)\b/)
    end

    def output_block(node)
      unsupported(node) unless %w[= != &=].include?(node.operator_location.slice) && node.ruby_source.match?(/\bdo\b/)
      variable = "_hamli_block_#{node.location.start_offset}"
      emit(:code, "#{variable} = #{node.ruby_source}")
      visit_body(node.body)
      @instructions << [:code, 'end']
      expression(variable, escape: escape_output?(node.operator_location.slice), line: @line)
    end

    def output(node)
      operator = node.operator_location.slice
      unsupported(node) unless node.body.empty? && %w[= &= != ~ &~ !~].include?(operator)
      expression(node.ruby_source, escape: escape_output?(operator))
    end

    def escape_output?(operator)
      operator.start_with?('&') || (@escape && !operator.start_with?('!'))
    end

    def interpolate(node)
      source = node.location.source.text
      offset = node.location.start_offset
      start = node.location.source.line_starts[node.location.start_line - 1]
      prefix = source.byteslice(start...offset).rstrip
      escape = prefix.end_with?('&', '&==') || (@escape && !prefix.end_with?('!', '!=='))
      node.body.each do |part|
        literal(source.byteslice(offset...part.location.start_offset).gsub('\\#{', '#{'))
        expression(part.content_location.slice, escape: escape, line: part.location.start_line)
        offset = part.location.end_offset
      end
      literal(source.byteslice(offset...node.location.end_offset).rstrip.gsub('\\#{', '#{'))
    end

    def expression(source, escape: true, line: @location.start_line)
      code = "(#{source}#{"\n" if source.include?('#')})"
      emit(:dynamic, escape ? "::ERB::Util.html_escape(#{code})" : code, line: line)
    end

    def emit(type, source, line: @location.start_line)
      if line > @line
        @instructions << [:code, "\n" * (line - @line)]
        @line = line
      end
      source = "#{source}\n" if type == :code && source.include?('#')
      @instructions << [type, source]
      @line += source.count("\n")
    end

    def literal(text)
      if @instructions.last.is_a?(Array) && @instructions.last.first == :static
        @instructions.last.last << text
      else
        @instructions << [:static, text.dup]
      end
    end

    def unsupported(node)
      raise NotImplementedError, "Line #{node.location.start_line}: #{node.class} #{node.slice.inspect}"
    end
  end
end
