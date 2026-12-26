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
      node = trim_trailing_whitespace(node)
      case node.name
      when 'coffee', 'coffeescript' then compile_coffee_filter(node)
      when 'erb' then compile_erb_filter(node)
      when 'markdown' then compile_markdown_filter(node)
      when 'ruby' then compile_ruby_filter(node)
      when 'sass', 'scss' then compile_sass_filter(node)
      when 'cdata', 'css', 'escaped', 'javascript', 'plain', 'preserve' then compile_text_filter(node)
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

    def compile_coffee_filter(node)
      @generator.append_static("<script>\n")
      compile_tilt_filter(node, 'coffee-script', name: 'coffee')
      @generator.append_static("</script>\n")
    end

    def compile_markdown_filter(node)
      compile_tilt_filter(node, 'redcarpet')
      @generator.append_static("\n")
    end

    def compile_sass_filter(node)
      @generator.append_static("<style>\n")
      compile_tilt_filter(node, 'a Sass compiler (sass-embedded, sassc or sass)')
      @generator.append_static("</style>\n")
    end

    def compile_tilt_filter(node, dependency, name: node.name)
      if node.body.empty?
        append_tilt_result_rendered_at_compile_time(node, dependency, name)
      else
        append_tilt_rendering_for_render_time(node, dependency, name)
      end
    end

    def append_tilt_result_rendered_at_compile_time(node, dependency, name)
      @generator.append_static(FilterCompiler.render_with_tilt(name, dependency, Interpolations.unescape(filter_text(node))))
    end

    def append_tilt_rendering_for_render_time(node, dependency, name)
      tilt_rendering_expression = "::Hamli::FilterCompiler.render_with_tilt(#{name.inspect}, #{dependency.inspect}, #{generated_filter_text_expression(node)})"
      @generator.append_dynamic(tilt_rendering_expression, line: node.location.start_line + 1)
    end

    def generated_filter_text_expression(node)
      fragments = []
      offset = Interpolations.each(node.body, node.location.source.line_starts.fetch(node.location.start_line)) do |first, last, part|
        fragments << generated_filter_literal(node, first, last, before_interpolation: true)
        fragments << "(#{normalize_newlines(part.content_location.slice)}).to_s"
      end
      fragments << generated_filter_literal(node, offset, node.location.end_byte_offset)
      "[#{fragments.join(', ')}].join"
    end

    def generated_filter_literal(node, first, last, before_interpolation: false)
      text = node.location.source.text.byteslice(first...last)
      text = text.sub(/\A[ \t]{0,#{node.body_indentation}}/, '') if first == node.location.source.line_starts[node.location.start_line]
      text = normalize_newlines(text).gsub(/\n[ \t]{0,#{node.body_indentation}}/, "\n")
      text = Interpolations.unescape(text, before_interpolation:)
      ("\n" * text.count("\n")) + text.inspect
    end

    def compile_erb_filter(node)
      lines = filter_lines(erb_source(node))
      skipped = skip_leading_blank_lines(node, lines)
      precompiled_expression = FilterCompiler.precompile_erb(filter_text(node, lines))
      @generator.append_dynamic(precompiled_expression, line: node.location.start_line + skipped)
      @generator.append_static("\n")
    end

    def erb_source(node)
      following = following_content_offset(node)
      return node.slice unless following

      text = node.location.source.text
      text.byteslice(node.location.start_byte_offset..text.byterindex(/[\r\n]/, following))
    end

    def compile_ruby_filter(node)
      @generator.append_code(filter_lines(node.slice).join, line: node.location.start_line + 1)
    end

    def compile_text_filter(node)
      lines = filter_lines(node.slice)
      opening, padding, closing = text_filter_wrapper(node.name)
      @generator.append_static(opening)
      skipped = skip_leading_blank_lines(node, lines)
      lines << '' if lines.empty?
      parts = node.body.reverse
      line = node.location.start_line + skipped + 1
      while line <= node.location.start_line + skipped + lines.size
        @generator.append_static(padding)
        line = compile_text_filter_line(node, line, node.body_indentation, parts) + 1
      end
      @generator.append_static(closing)
      @generator.append_static("\n") if node.name == 'preserve'
      @generator.append_static(plain_newlines(node)) if node.name == 'plain' && node.slice.match?(Interpolations::MARKER)
    end

    def text_filter_wrapper(name)
      case name
      when 'cdata' then ["<![CDATA[\n", '    ', "]]>\n"]
      when 'css'
        return ["<style>\n", '  ', "</style>\n"] unless @format == :xhtml

        ["<style type='text/css'>\n  /*<![CDATA[*/\n", '    ', "  /*]]>*/\n</style>\n"]
      when 'javascript'
        return ["<script>\n", '  ', "</script>\n"] unless @format == :xhtml

        ["<script type='text/javascript'>\n  //<![CDATA[\n", '    ', "  //]]>\n</script>\n"]
      else ['', '', '']
      end
    end

    def compile_text_filter_line(node, line, indentation, parts)
      source = node.location.source
      offset = source.line_starts[line - 1] || node.location.end_byte_offset
      while parts.last && parts.last.location.start_line == line
        part = parts.pop
        append_static_text(node, source.text.byteslice(offset...part.location.start_byte_offset), indentation, before_interpolation: true)
        @generator.append_expression(
          normalize_newlines(part.content_location.slice),
          escape: node.name == 'escaped',
          line:,
          trailing_comment: part.trailing_comment
        )
        offset = part.location.end_byte_offset
        line = part.location.end_line
        indentation = 0
      end
      last = [source.line_starts[line], node.location.end_byte_offset].compact.min
      append_static_text(node, source.text.byteslice(offset...last).chomp, indentation)
      @generator.append_static(node.name == 'preserve' ? '&#x000A;' : "\n")
      line
    end

    def append_static_text(node, text, indentation, before_interpolation: false)
      text = Interpolations.unescape(text[indentation..].to_s, before_interpolation:)
      @generator.append_static(node.name == 'escaped' ? ERB::Util.html_escape(text) : text)
    end

    def plain_newlines(node)
      text = node.location.source.text
      following = following_content_offset(node)
      return "\n" unless following

      normalize_newlines(text.byteslice(node.location.end_byte_offset...following)).delete(" \t")
    end

    def trim_trailing_whitespace(node)
      return node if keep_trailing_whitespace?(node) && following_content_offset(node)

      FilterNode.new(
        node.location.byte_subrange(0...node.slice.rstrip.bytesize),
        node.name,
        node.body,
        body_indentation: node.body_indentation,
        indentation: node.indentation
      )
    end

    def keep_trailing_whitespace?(node)
      case node.name
      when 'cdata', 'css', 'escaped', 'javascript', 'preserve' then false
      when 'plain' then node.slice.match?(Interpolations::MARKER)
      else true
      end
    end

    def following_content_offset(node)
      node.location.source.text.byteindex(/\S/, node.location.end_byte_offset)
    end

    def filter_lines(source)
      normalize_newlines(source).lines.drop(1)
    end

    def filter_text(node, lines = filter_lines(node.slice))
      lines.map { |line| "#{line[node.body_indentation..].to_s.chomp}\n" }.join
    end

    def normalize_newlines(text)
      text.gsub(/\r\n?/, "\n")
    end

    def skip_leading_blank_lines(node, lines)
      skipped = 0
      while (line = lines.first) && line.strip.empty? && line[/\A[ \t]*/].size <= node.indentation
        lines.shift
        skipped += 1
      end
      skipped
    end

    def unsupported(node)
      raise UnsupportedFeatureError.new(node.location, "unsupported filter #{node.name}", filename: @filename)
    end
  end
end
