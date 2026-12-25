# frozen_string_literal: true

require 'erb'

module Hamli
  class FilterCompiler
    def initialize(generator, format, filename: nil)
      @generator = generator
      @format = format
      @filename = filename
    end

    def call(node)
      case node.name
      when 'coffee', 'coffeescript'
        @generator.append_static("<script>\n")
        compile_with_tilt(node, 'coffee-script', name: 'coffee')
        @generator.append_static("</script>\n")
      when 'erb'
        compile_erb(node)
      when 'markdown'
        compile_with_tilt(node, 'redcarpet')
        @generator.append_static("\n")
      when 'ruby'
        @generator.append_code(filter_lines(node.slice).join, line: node.location.start_line + 1)
      when 'cdata', 'css', 'plain', 'javascript', 'escaped', 'preserve'
        filter_content(node)
      when 'sass', 'scss'
        @generator.append_static("<style>\n")
        compile_with_tilt(node, 'a Sass compiler (sass-embedded, sassc or sass)')
        @generator.append_static("</style>\n")
      else unsupported(node)
      end
    end

    def self.precompile_erb(text)
      tilt_template('erb', 'erb').new { text }.send(:precompiled, {}).first
    end

    def self.render_with_tilt(name, dependency, text)
      template = tilt_template(name, dependency)
      return render_coffee(template, text) if name == 'coffee'
      return template.new(cache: false) { text }.render.gsub(/^/, '  ') if %w[sass scss].include?(name)

      template.new { text }.render
    end

    def self.render_coffee(template, text)
      template.new { text }.render.gsub(/^/, '  ')
    rescue ::ExecJS::RuntimeUnavailable
      raise LoadError, 'CoffeeScript requires a JavaScript runtime supported by ExecJS, such as Node.js'
    end

    def self.tilt_template(name, dependency)
      require 'tilt'
      ::Tilt["t.#{name}"] || raise(LoadError)
    rescue LoadError
      raise LoadError, "Install tilt and #{dependency} to use the :#{name} filter"
    end

    private_class_method :render_coffee, :tilt_template

    private

    def compile_erb(node)
      expression = FilterCompiler.precompile_erb(filter_text(node, erb_source(node)))
      @generator.append_dynamic(expression, line: node.location.start_line)
      @generator.append_static("\n")
    end

    def erb_source(node)
      location = node.location
      text = location.source.text
      following = text.byteindex(/\S/, location.end_byte_offset)
      return node.slice.rstrip unless following

      text.byteslice(location.start_byte_offset..text.byterindex(/[\r\n]/, following))
    end

    def compile_with_tilt(node, dependency, name: node.name)
      if node.body.empty?
        @generator.append_static(FilterCompiler.render_with_tilt(name, dependency, Interpolations.unescape(filter_text(node))))
      else
        expression = "::Hamli::FilterCompiler.render_with_tilt(#{name.inspect}, #{dependency.inspect}, #{filter_expression(node)})"
        @generator.append_dynamic(expression, line: node.location.start_line + 1)
      end
    end

    def normalize_newlines(text)
      text.gsub(/\r\n?/, "\n")
    end

    def filter_lines(source)
      normalize_newlines(source).lines.drop(1)
    end

    def filter_text(node, source = node.slice)
      filter_lines(source).map { |line| "#{line[node.body_indentation..].to_s.chomp}\n" }.join
    end

    def filter_expression(node)
      fragments = []
      offset = Interpolations.each(node.body, node.location.source.line_starts.fetch(node.location.start_line)) do |first, last, part|
        fragments << filter_literal(node, first, last, before_interpolation: true)
        fragments << "(#{normalize_newlines(part.content_location.slice)}).to_s"
      end
      fragments << filter_literal(node, offset, node.location.end_byte_offset)
      "[#{fragments.join(', ')}].join"
    end

    def filter_literal(node, first, last, before_interpolation: false)
      text = node.location.source.text.byteslice(first...last)
      text = text.sub(/\A[ \t]{0,#{node.body_indentation}}/, '') if first == node.location.source.line_starts[node.location.start_line]
      text = normalize_newlines(text).gsub(/\n[ \t]{0,#{node.body_indentation}}/, "\n")
      text = Interpolations.unescape(text, before_interpolation:)
      ("\n" * text.count("\n")) + text.inspect
    end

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
      return node.body_indentation if %w[escaped javascript plain].include?(node.name) && node.body_indentation

      lines.reject { |line| line.strip.empty? }.map { |line| line[/\A\s*/].size }.min || 0
    end

    def skip_leading_blank_lines(node, lines)
      return 0 unless %w[escaped plain].include?(node.name)

      skipped = 0
      while (line = lines.first) && line.strip.empty? && line[/\A[ \t]*/].size <= node.indentation
        lines.shift
        skipped += 1
      end
      skipped
    end

    def filter_content(node)
      lines = filter_lines(node.slice)
      indentation = filter_indentation(node, lines)
      opening, padding, closing = filter_wrapper(node.name)
      @generator.append_static(opening)
      skipped = skip_leading_blank_lines(node, lines)
      lines << '' if lines.empty? && (node.name == 'plain' || !opening.empty?)
      parts = node.body.reverse
      line = node.location.start_line + skipped + 1
      while line <= node.location.start_line + skipped + lines.size
        @generator.append_static(padding)
        line = filter_line(node, line, indentation, parts) + 1
      end
      @generator.append_static(closing)
      @generator.append_static("\n") if node.name == 'preserve'
      @generator.append_static(plain_newlines(node)) if node.name == 'plain' && node.slice.match?(Interpolations::MARKER)
    end

    def plain_newlines(node)
      text = node.location.source.text
      offset = node.location.end_byte_offset
      following = text.byteindex(/\S/, offset)
      return "\n" unless following

      normalize_newlines(text.byteslice(offset...following)).delete(" \t")
    end

    def filter_line(node, line, indentation, parts)
      source = node.location.source
      offset = source.line_starts[line - 1] || node.location.end_byte_offset
      while parts.last && parts.last.location.start_line == line
        part = parts.pop
        append_literal(node, source.text.byteslice(offset...part.location.start_byte_offset), indentation, before_interpolation: true)
        @generator.append_expression(normalize_newlines(part.content_location.slice), escape: node.name == 'escaped', line:)
        offset = part.location.end_byte_offset
        line = part.location.end_line
        indentation = 0
      end
      last = [source.line_starts[line], node.location.end_byte_offset].compact.min
      append_literal(node, source.text.byteslice(offset...last).chomp, indentation)
      @generator.append_static(node.name == 'preserve' ? '&#x000A;' : "\n")
      line
    end

    def append_literal(node, text, indentation, before_interpolation: false)
      text = Interpolations.unescape(text[indentation..].to_s, before_interpolation:)
      @generator.append_static(node.name == 'escaped' ? ERB::Util.html_escape(text) : text)
    end

    def unsupported(node)
      raise UnsupportedFeatureError.new(node.location, "unsupported filter #{node.name}", filename: @filename)
    end
  end
end
