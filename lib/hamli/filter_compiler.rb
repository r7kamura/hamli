# frozen_string_literal: true

module Hamli
  class FilterCompiler
    def initialize(generator, format)
      @generator = generator
      @format = format
    end

    def call(node)
      case node.name
      when 'ruby'
        @generator.append_code(node.slice.lines.drop(1).join, line: node.location.start_line + 1)
      when 'cdata', 'css', 'plain', 'javascript', 'escaped', 'preserve'
        filter_content(node)
      else unsupported(node)
      end
    end

    private

    def filter_wrapper(name)
      case name
      when 'cdata' then ["<![CDATA[\n", '    ', "]]>\n"]
      when 'javascript'
        return ["<script>\n", '  ', "</script>\n"] unless @format == :xhtml

        ["<script type='text/javascript'>\n  //<![CDATA[\n", '    ', "  //]]>\n</script>\n"]
      when 'css'
        return ["<style>\n", '  ', "</style>\n"] unless @format == :xhtml

        ["<style type='text/css'>\n  /*<![CDATA[*/\n", '    ', "  /*]]>*/\n</style>\n"]
      else ['', '', '']
      end
    end

    def filter_indentation(node, lines)
      return node.body_indentation if node.name == 'javascript' && node.body_indentation

      lines.reject { |line| line.strip.empty? }.map { |line| line[/\A\s*/].size }.min || 0
    end

    def filter_content(node)
      lines = node.slice.gsub("\r\n", "\n").lines.drop(1)
      indentation = filter_indentation(node, lines)
      opening, padding, closing = filter_wrapper(node.name)
      @generator.append_static(opening)
      expressions = node.body.group_by { |part| part.location.start_line }
      lines << '' if lines.empty? && (node.name == 'plain' || !opening.empty?)
      lines.each_with_index do |line, index|
        @generator.append_static(padding)
        parts = expressions.fetch(node.location.start_line + index + 1, [])
        filter_line(node, line[indentation..].to_s.chomp, parts)
      end
      @generator.append_static(closing)
      @generator.append_static("\n") if node.name == 'preserve' || (node.name == 'plain' && !node.body.empty?)
    end

    def filter_line(node, text, parts)
      escaped = node.name == 'escaped'
      parts.each do |part|
        prefix, separator, text = text.partition(part.slice)
        unsupported(node) if separator.empty? || !part.is_a?(InterpolationNode)
        @generator.append_static(escaped ? ERB::Util.html_escape(prefix) : prefix)
        @generator.append_expression(part.content_location.slice, escape: escaped, line: part.location.start_line)
      end
      @generator.append_static(escaped ? ERB::Util.html_escape(text) : text)
      @generator.append_static(node.name == 'preserve' ? '&#x000A;' : "\n")
    end

    def unsupported(node)
      raise NotImplementedError, "Line #{node.location.start_line}: unsupported filter #{node.name}"
    end
  end
end
