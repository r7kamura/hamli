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
      return recover_from_attribute_error(attribute_error) if attribute_error

      separated = @scanner.skip(/[ \t]+/)
      @scanner.skip_closing_pipe if separated
      return finish_self_closing_tag if self_closing
      return parse_nested_trees if @scanner.end_of_line?

      content = separated ? parse_explicit_text : parse_content(header)
      content ? [content].freeze : [].freeze
    end

    def recover_from_attribute_error(error)
      @errors << error
      @scanner.skip_line_content
      finish_line([].freeze)
    end

    def finish_self_closing_tag
      unless @scanner.end_of_line?
        start = @scanner.pos
        @scanner.skip_line_content
        @errors << Diagnostic.new(location(start, @scanner.pos), 'self-closing tag cannot have content')
      end
      finish_line([].freeze)
    end

    def parse_content(header = nil)
      operator = scan_text_operator(header)
      return parse_explicit_text(operator) if operator

      start = @scanner.pos
      operator_bytesize = @scanner.skip(/[!&]?[=~]/)
      return parse_output(start, operator_bytesize) if operator_bytesize

      parse_unmarked_text(header)
    end

    def parse_output(start, operator_bytesize)
      scan_script(start) do |span, code, joined|
        return reject_line(location(start, start + operator_bytesize), 'expected Ruby expression') if span.byte_length.zero?

        children = parse_output_children(span, joined || code)
        OutputNode.new(span, children, start, operator_bytesize, joined)
      end
    end

    def parse_output_children(span, code)
      parse_nested_trees do
        next unless RubyScanner.valid?(code)

        @errors << Diagnostic.new(span, 'cannot nest content under an output expression')
      end
    end

    def parse_control(start)
      scan_script(start) do |span, code, joined|
        return reject_line(span, 'explicit end') if code == 'end'

        ControlNode.new(span, parse_nested_trees, start, 1, joined)
      end
    end

    def scan_script(start)
      spaced = @scanner.skip(/[ \t]+/)
      first = @scanner.pos
      code = @scanner.scan_line_content
      return reject_line(location(start, @scanner.pos), 'unsupported syntax') if code.start_with?('=')

      code.rstrip!
      joined = join_script(code, spaced:)
      yield location(first, @scanner.pos), code, joined
    end

    def check_invalid_else(node, siblings)
      return unless node.is_a?(ControlNode)
      return unless node.slice.match?(/\Aelse\b/) && node.continuation?
      return if siblings.reverse_each.any?(ScriptNode)

      first = node.location.start_byte_offset
      error = Diagnostic.new(location(first, first + 'else'.bytesize), 'unexpected else')
      insert_before_child_errors(node, error)
    end

    def insert_before_child_errors(node, error)
      first_child_error = @errors.index { |item| item.location.start_byte_offset > node.location.end_byte_offset }
      @errors.insert(first_child_error || @errors.size, error)
    end

    def join_script(line, spaced:)
      return continue_script(' |').lstrip if spaced && line == '|'
      return unless PipeContinuations.marker?(line) || continues_after_comma?(line)

      continue_script(line)
    end

    def continue_script(line)
      code = +''
      loop do
        if PipeContinuations.marker?(line)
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

    def continues_after_comma?(line)
      line.end_with?(',') && line.bytesize > 1 && !line.match?(/(?:\A|\W)\?,\z|\?\\,\z/)
    end

    def scan_text_operator(header)
      unless header
        escape = scan_location(/\\/)
        return escape if escape
      end

      operator = scan_location(/[!&]?==|[!&](?= |#\{)/)
      operator ||= scan_location(/[!&](?![=~])/) if header
      @scanner.skip(/[ \t]*/) if operator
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

    def unsupported_tag_content?(text, header)
      return true if text.start_with?('[')

      text.start_with?('#', '(', '.', '{') && !header.slice.end_with?(')', '<', '>', ']', '}')
    end

    def finish_text(text, first, allow_opening_pipe:, operator: nil)
      multiline = multiline_text?(text.rstrip, first, allow_opening_pipe:)
      @scanner.skip_pipe_continuations if multiline

      span = location(first, @scanner.pos)
      text = span.slice if multiline
      node = interpolated_text_node(span, text, operator:, multiline:)
      finish_line(node || TextNode.new(span, operator, multiline:))
    end

    def multiline_text?(line, first, allow_opening_pipe:)
      return true if allow_opening_pipe && line == '|' && @scanner.after_space?(first)

      PipeContinuations.marker?(line)
    end

    def interpolated_text_node(span, text, multiline:, operator: nil)
      return unless text.match?(Interpolations::OPENING)

      parts = Interpolations.parse(span, text:, errors: @errors)
      InterpolatedTextNode.new(span, parts, operator, multiline:)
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
      multiline = PipeContinuations.marker?(line.rstrip)
      @scanner.skip_pipe_continuations if multiline
      span = location(start, @scanner.pos)
      condition, header_bytesize = HtmlCommentHeader.parse(span.slice)
      content_span = span.byte_subrange(header_bytesize..)
      text = content_span.slice
      content = interpolated_text_node(content_span, text, multiline:)
      body = parse_html_comment_body(text, multiline:)
      HtmlCommentNode.new(span, body, content, condition:, text:, multiline:)
    end

    def parse_html_comment_body(text, multiline:)
      return parse_nested_trees if HtmlCommentNode.normalize_text(text, multiline).empty?

      finish_line([].freeze)
    end

    def parse_filter(start, name)
      span = flat_block_location(start)
      name = name.downcase
      expressions = parse_filter_interpolations(name, span)
      node = FilterNode.new(
        span, name, expressions,
        indentation: @scanner.indentation_width,
        body_indentation: @scanner.child_indentation_width
      )
      finish_line(node)
    end

    def parse_filter_interpolations(name, span)
      return [] unless FilterNode.supports_interpolation?(name)

      Interpolations.parse(span, errors: @errors)
    end

    def flat_block_location(start)
      @scanner.skip_flat_lines do |first, last|
        @errors << Diagnostic.new(location(first, last), 'unexpected indentation')
      end
      location(start, @scanner.pos)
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
