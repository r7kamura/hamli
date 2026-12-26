# frozen_string_literal: true

module Hamli
  # document     = trees
  # trees        = { tree }
  # tree         = tag
  #                | output
  #                | control
  #                | html_comment
  #                | haml_comment
  #                | filter
  #                | doctype
  #                | text
  # tag          = ( "%" | "." | "#" )         ... [ indented trees ]
  # output       = [ "!" | "&" ] ( "=" | "~" ) ... [ indented trees ]
  # control      = "-"                         ... [ indented trees ]
  # html_comment = "/"                         ... [ indented trees ]
  # haml_comment = "-#"                        ... [ indented text  ]
  # filter       = ":"                         ... [ indented text  ]
  # doctype      = "!!!"                       ...
  # text         =                             ...
  class Parser
    def initialize(text)
      @source = Source.new(text)
      @scanner = Scanner.new(@source.text)
      @errors = []
      @attribute_parser = AttributeParser.new(@source, @scanner)
    end

    def parse
      if (error = @source.find_encoding_error)
        ParseResult.new(errors: [error])
      else
        ParseResult.new(document: parse_document, errors: @errors)
      end
    end

    private

    def parse_document
      @scanner.seek_nonblank_line
      Document.new(@source.location, parse_trees)
    end

    def parse_trees
      nodes = []
      until @scanner.lines_finished?
        if @scanner.unexpected_indentation?
          recover_from_indentation_error
          next
        end

        node = parse_tree
        next unless node

        check_invalid_else(node, nodes)
        nodes << node
      end
      nodes.freeze
    end

    def parse_tree
      start = @scanner.pos

      if scan_haml_comment
        parse_haml_comment(start)
      elsif scan_control_marker
        parse_control(start)
      elsif (name = scan_filter_name)
        parse_filter(start, name)
      elsif (line = scan_html_comment)
        parse_html_comment(start, line)
      elsif scan_doctype_marker
        parse_doctype(start)
      elsif (name = scan_tag_name)
        parse_tag(start, name)
      else
        parse_content
      end
    end

    def parse_nested_trees
      @scanner.seek_nonblank_line
      return [].freeze unless @scanner.at_child_indentation?

      yield if block_given?
      @scanner.with_child_indentation { parse_trees }
    end

    def finish_line(value)
      @scanner.seek_nonblank_line
      value
    end

    def parse_tag(start, name)
      attributes = []
      attribute_error = @attribute_parser.parse_into(attributes)
      whitespace_control = scan_location(/<>|><|[<>]/)
      slash = scan_location(%r{/})
      header = location(start, @scanner.pos)
      body = parse_tag_body(header, attribute_error:, self_closing: !slash.nil?)
      TagNode.new(header, name, attributes, body, slash, whitespace_control)
    end

    def parse_tag_body(header, attribute_error:, self_closing:)
      if attribute_error
        @errors << attribute_error
        @scanner.skip_line_content
        return finish_line([].freeze)
      end
      return finish_self_closing_tag if self_closing
      return parse_nested_trees if @scanner.end_of_line?

      if @scanner.skip(/[ \t]+/)
        @scanner.skip_closing_pipe
        return parse_nested_trees if @scanner.end_of_line?

        content = parse_explicit_text
      else
        content = parse_content(header)
      end
      content ? [content].freeze : [].freeze
    end

    def finish_self_closing_tag
      @scanner.skip_closing_pipe if @scanner.skip(/[ \t]+/)
      unless @scanner.end_of_line?
        start = @scanner.pos
        @scanner.skip_line_content
        @errors << Diagnostic.new(location(start, @scanner.pos), 'self-closing tag cannot have content')
      end
      finish_line([].freeze)
    end

    def parse_content(header = nil)
      operator = parse_text_operator(header)
      return parse_explicit_text(operator) if operator

      start = @scanner.pos
      operator_bytesize = @scanner.skip(/[!&]?[=~]/)
      return parse_output(start, operator_bytesize) if operator_bytesize

      parse_unmarked_text(header)
    end

    def parse_output(start, operator_bytesize)
      @scanner.skip(/[ \t]+/)
      first = @scanner.pos
      body = @scanner.scan_line_content
      return reject_line(location(start, start + operator_bytesize), 'expected Ruby expression') if body.empty?
      return reject_line(location(start, @scanner.pos), 'unsupported syntax') if body.start_with?('=')

      body.rstrip!
      joined = join_script(body, spaced: first > start + operator_bytesize)
      span = location(first, @scanner.pos)
      children = parse_nested_trees do
        next unless RubyScanner.valid?(joined || body)

        @errors << Diagnostic.new(span, 'cannot nest content under an output expression')
      end
      OutputNode.new(span, children, start, operator_bytesize, joined)
    end

    def parse_control(start)
      @scanner.skip(/[ \t]+/)
      first = @scanner.pos
      body = @scanner.scan_line_content
      return reject_line(location(start, @scanner.pos), 'unsupported syntax') if body.start_with?('=')

      body.rstrip!
      return reject_line(location(first, @scanner.pos), 'explicit end') if body == 'end'

      joined = join_script(body, spaced: first > start + 1)
      span = location(first, @scanner.pos)
      ControlNode.new(span, parse_nested_trees, start, 1, joined)
    end

    def check_invalid_else(node, siblings)
      return unless node.is_a?(ControlNode)
      return unless node.slice.match?(/\Aelse\b/) && node.continuation?
      return if siblings.reverse_each.any?(ScriptNode)

      first = node.location.start_byte_offset
      error = Diagnostic.new(location(first, first + 'else'.bytesize), 'unexpected else')
      first_child_error = @errors.index { |item| item.location.start_byte_offset > node.location.end_byte_offset }
      @errors.insert(first_child_error || @errors.size, error)
    end

    def join_script(body, spaced:)
      if body == '|' && spaced
        continue_script(' |').lstrip
      elsif ends_with_pipe?(body) || continues_after_comma?(body)
        continue_script(body)
      end
    end

    def continue_script(line)
      code = +''
      loop do
        if ends_with_pipe?(line)
          append_pipe_lines(code, line)
          break unless continues_after_comma?(code)
        else
          code << line
          break unless continues_after_comma?(line)
        end

        line = @scanner.next_script_line
        unless line
          @errors << Diagnostic.new(location(@scanner.pos, @scanner.pos), 'expected Ruby continuation')
          break
        end
        code << ' '
      end
      code
    end

    def append_pipe_lines(code, line)
      while line
        code << line.chop
        line = @scanner.next_script_line(pipe_only: true)
      end
      code.rstrip!
    end

    def ends_with_pipe?(line)
      PipeContinuations.marker?(line)
    end

    def continues_after_comma?(line)
      line.end_with?(',') && line.bytesize > 1 && !line.match?(/(?:\A|\W)\?,\z|\?\\,\z/)
    end

    def parse_text_operator(header)
      start = @scanner.pos
      return location(start, @scanner.pos) if !header && @scanner.skip(/\\/)
      return unless @scanner.skip(/[!&]?==|[!&](?= |#\{)/) || (header && @scanner.skip(/[!&](?![=~])/))

      operator = location(start, @scanner.pos)
      @scanner.skip(/[ \t]*/)
      operator
    end

    def parse_unmarked_text(header)
      first = @scanner.pos
      text = @scanner.scan_line_content
      if header
        return reject_line(location(first, @scanner.pos), 'unsupported syntax') if unsupported_tag_content?(text, header)
      else
        return reject_line(location(first, first + 1), 'expected ID after #') if text.match?(/\A#(?![{@$])/)
        return reject_line(location(first, @scanner.pos), 'unsupported syntax') if text.empty? || text.start_with?('%', ':', '.', "\t")
      end

      finish_text(text, first, allow_opening_pipe: !header.nil?)
    end

    def parse_explicit_text(operator = nil)
      first = @scanner.pos
      finish_text(@scanner.scan_line_content, first, operator:, allow_opening_pipe: true)
    end

    def unsupported_tag_content?(body, header)
      return true if body.start_with?('[')

      body.start_with?('#', '(', '.', '{') && !header.slice.end_with?(')', '<', '>', ']', '}')
    end

    def finish_text(text, first, allow_opening_pipe:, operator: nil)
      trimmed = text.rstrip
      opening_pipe = allow_opening_pipe && trimmed == '|' && @scanner.after_space?(first)
      multiline = opening_pipe || ends_with_pipe?(trimmed)
      @scanner.skip_pipe_continuations if multiline

      span = location(first, @scanner.pos)
      text = span.slice if multiline
      node = if text.match?(Interpolations::OPENING)
               InterpolatedTextNode.new(span, interpolations(text, first).freeze, operator, multiline:)
             else
               TextNode.new(span, operator, multiline:)
             end
      finish_line(node)
    end

    def parse_doctype(start)
      @scanner.skip(/[ \t]*/)
      first = @scanner.pos
      length = @scanner.scan_line_content.rstrip.bytesize
      type = location(first, first + length) if length.positive?
      finish_line(DoctypeNode.new(location(start, @scanner.pos), type))
    end

    def parse_haml_comment(start)
      finish_line(HamlCommentNode.new(flat_block_location(start)))
    end

    def parse_html_comment(start, line)
      multiline = ends_with_pipe?(line.rstrip)
      @scanner.skip_pipe_continuations if multiline
      last = @scanner.pos
      span = location(start, last)
      condition, header_bytesize = HtmlCommentHeader.parse(span.slice)
      first = start + header_bytesize
      text = @source.text.byteslice(first...last)
      content = InterpolatedTextNode.new(location(first, last), interpolations(text, first).freeze, multiline:) if text.match?(Interpolations::OPENING)
      empty = HtmlCommentNode.normalize_text(text, multiline).empty?
      body = empty ? parse_nested_trees : finish_line([].freeze)
      HtmlCommentNode.new(span, body, content, condition:, text:, multiline:)
    end

    def parse_filter(start, name)
      span = flat_block_location(start)
      name = name.downcase
      expressions = FilterNode.supports_interpolation?(name) ? interpolations(span.slice, span.start_byte_offset) : []
      node = FilterNode.new(
        span, name, expressions,
        indentation: @scanner.indentation_width,
        body_indentation: @scanner.child_indentation_width
      )
      finish_line(node)
    end

    def flat_block_location(start)
      @scanner.skip_flat_lines do |first, last|
        @errors << Diagnostic.new(location(first, last), 'unexpected indentation')
      end
      location(start, @scanner.pos)
    end

    def interpolations(text, start_byte_offset)
      parts = []
      byte_offset = 0
      while (opening = text.byteindex(Interpolations::OPENING, byte_offset))
        if escaped_interpolation?(text, opening)
          byte_offset = opening + 2
          next
        end

        length = RubyScanner.interpolation_bytesize(text, opening)
        unless length
          @errors << Diagnostic.new(location(start_byte_offset + opening, start_byte_offset + text.bytesize), 'unclosed interpolation')
          break
        end

        byte_offset = opening + length
        parts << InterpolationNode.new(location(start_byte_offset + opening, start_byte_offset + byte_offset))
      end
      parts
    end

    def escaped_interpolation?(text, opening)
      backslashes = 0
      backslashes += 1 while opening > backslashes && text.getbyte(opening - backslashes - 1) == '\\'.ord
      backslashes.odd?
    end

    def recover_from_indentation_error
      start = @scanner.pos
      @scanner.skip_line_content
      @scanner.skip_line_break
      reject_line(location(start, @scanner.pos), 'unexpected indentation')
    end

    def reject_line(span, message)
      @errors << Diagnostic.new(span, message)
      finish_line(nil)
    end

    def scan_haml_comment
      @scanner.skip(/-#[^\r\n]*/)
    end

    def scan_control_marker
      @scanner.skip(/-/)
    end

    def scan_filter_name
      @scanner[1] if @scanner.skip(/:(\w+)[ \t]*(?=\r|\n|\z)/)
    end

    def scan_html_comment
      @scanner.scan(%r{/[^\r\n]*})
    end

    def scan_doctype_marker
      @scanner.skip(/!!!/)
    end

    def scan_tag_name
      return @scanner[1] if @scanner.skip(/%([\w:-]+)/)
      return unless @scanner.match?(/[.#][\w:@-]/)
      return if @scanner.match?(Interpolations::VARIABLE)

      'div'
    end

    def scan_location(pattern)
      start = @scanner.pos
      location(start, @scanner.pos) if @scanner.skip(pattern)
    end

    def location(start_byte_offset, end_byte_offset)
      Location.new(@source, start_byte_offset, end_byte_offset)
    end
  end
end
