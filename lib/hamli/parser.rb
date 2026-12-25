# frozen_string_literal: true

module Hamli
  class Parser
    COMMENT_CONDITION_TRAILER = /\A\s*#{PipeContinuations::LINE_BREAK}?/
    COMMENT_MARKER = %r{\A/\s*#{PipeContinuations::LINE_BREAK}?\s*#{PipeContinuations::LINE_BREAK}?}
    COMMENT_PREFIX = %r{\A/\s*#{PipeContinuations::LINE_BREAK}?(!?)\[}
    EMPTY_BODY = [].freeze
    INTERPOLATING_FILTERS = %w[cdata coffee coffeescript css escaped javascript less markdown plain preserve sass scss].freeze

    def call(text)
      @source = Source.new(text)
      @errors = []
      @scanner = Scanner.new(@source.text)
      @scanner.skip_byte_order_mark
      @attribute_parser = AttributeParser.new(@source, @scanner, @errors)
      document = parse_document
      ParseResult.new(document, @errors)
    end

    private

    def parse_document
      if unsupported_encoding?
        report_unsupported_encoding
      elsif @source.text.valid_encoding?
        @scanner.advance
        body = parse_body(0)
      else
        report_invalid_encoding(@source.text)
      end
      Document.new(location(0, @source.text.bytesize), body || EMPTY_BODY)
    end

    def unsupported_encoding?
      !@source.text.encoding.ascii_compatible?
    end

    def report_unsupported_encoding
      @errors << Diagnostic.new(location(0, 0), "unsupported encoding #{@source.text.encoding}")
    end

    def report_invalid_encoding(text)
      offset = 0
      text.each_char do |character|
        break unless character.valid_encoding?

        offset += character.bytesize
      end
      @errors << Diagnostic.new(location(offset, offset + 1), "invalid #{text.encoding} character")
    end

    def location(first, last)
      Location.new(@source, first, last)
    end

    def parse_body(depth)
      nodes = []
      while (current = @scanner.depth)
        if current == depth
          node = parse_line(nodes)
          nodes << node if node
        elsif current == :invalid || current > depth
          reject_indentation
        else
          break
        end
      end
      nodes.freeze
    end

    def parse_nested_body
      depth = @scanner.depth + 1
      @scanner.advance
      return EMPTY_BODY unless @scanner.depth == depth

      yield if block_given?
      parse_body(depth)
    end

    def finish_line(value)
      @scanner.advance
      value
    end

    def reject_indentation
      start = @scanner.pos
      @scanner.skip_line_content
      @scanner.skip_line_break
      @errors << Diagnostic.new(location(start, @scanner.pos), 'unexpected indentation')
      @scanner.advance
    end

    def parse_line(siblings)
      start = @scanner.pos
      if @scanner.skip(/-#[^\r\n]*/)
        finish_line(HamlCommentNode.new(flat_location(start)))
      elsif @scanner.skip(/-/)
        parse_control(start, siblings)
      elsif @scanner.skip(/:(\w+)[ \t]*(?=\r|\n|\z)/)
        name = @scanner[1]
        finish_line(parse_filter(flat_location(start), name))
      elsif (line = @scanner.scan(%r{/[^\r\n]*}))
        parse_comment(start, line)
      elsif @scanner.skip(/!!!/)
        finish_line(parse_doctype(start))
      else
        parse_tag(start) || parse_content
      end
    end

    def flat_location(start)
      @scanner.skip_flat_body do |first, last|
        @errors << Diagnostic.new(location(first, last), 'unexpected indentation')
      end
      location(start, @scanner.pos)
    end

    def parse_tag(start)
      name = @scanner[1] if @scanner.skip(/%([\w:-]+)/)
      return unless name || @scanner.match?(/[.#][\w:@-]/)
      return if !name && @scanner.match?(Interpolations::VARIABLE)

      error_count = @errors.size
      attributes = @attribute_parser.parse
      whitespace_control = location(@scanner.pos - @scanner.matched_size, @scanner.pos) if @scanner.skip(/<>|><|[<>]/)
      slash = location(@scanner.pos - 1, @scanner.pos) if @scanner.skip(%r{/})
      header = location(start, @scanner.pos)
      body = if @errors.size > error_count
               @scanner.skip_line_content
               finish_line(EMPTY_BODY)
             elsif slash
               finish_self_closing_tag
               finish_line(EMPTY_BODY)
             elsif @scanner.end_of_line?
               parse_nested_body
             else
               parse_inline_content(header)
             end
      TagNode.new(header, name || 'div', attributes, body, slash, whitespace_control)
    end

    def parse_inline_content(header)
      spaced = @scanner.skip(/[ \t]+/)
      @scanner.skip_closing_pipe if spaced
      return parse_nested_body if spaced && @scanner.end_of_line?

      content = parse_content(header, spaced:)
      content ? [content].freeze : EMPTY_BODY
    end

    def finish_self_closing_tag
      @scanner.skip_closing_pipe if @scanner.skip(/[ \t]+/)
      return if @scanner.end_of_line?

      first = @scanner.pos
      @scanner.skip_line_content
      @errors << Diagnostic.new(location(first, @scanner.pos), 'self-closing tag cannot have content')
      nil
    end

    def parse_content(header = nil, spaced: false)
      text_operator = parse_text_operator(header) unless spaced
      operator_offset = @scanner.pos
      marker = @scanner.scan(/[!&]?[=~]/) unless spaced || text_operator
      @scanner.skip(/[ \t]+/) if marker
      first = @scanner.pos
      @scanner.skip_line_content
      last = @scanner.pos
      if marker && first == last
        @errors << Diagnostic.new(location(operator_offset, operator_offset + marker.bytesize), 'expected Ruby expression')
        return finish_line(nil)
      end

      body = @scanner.matched
      if !header && !marker && !text_operator && body.start_with?('#') && !body.match?(/\A#[{@$]/)
        @errors << Diagnostic.new(location(first, first + 1), 'expected ID after #')
        return finish_line(nil)
      end

      if !text_operator && unsupported?(body, marker, header, spaced)
        @errors << Diagnostic.new(location(operator_offset, last), 'unsupported syntax')
        return finish_line(nil)
      end

      return finish_line(parse_text_content(header, text_operator, first, last, body)) unless marker

      body.rstrip!
      joined = join_script(body, first, operator_offset + marker.bytesize)
      span = location(first, @scanner.pos)
      children = parse_nested_body do
        next unless RubyScanner.valid?(joined || span.slice.rstrip)

        @errors << Diagnostic.new(span, 'cannot nest content under an output expression')
      end
      OutputNode.new(span, children, operator_offset, marker.bytesize, joined)
    end

    def parse_control(start, siblings)
      @scanner.skip(/[ \t]+/)
      first = @scanner.pos
      body = @scanner.scan(/[^\r\n]*/)
      if body.start_with?('=')
        @errors << Diagnostic.new(location(start, @scanner.pos), 'unsupported syntax')
        return finish_line(nil)
      end
      body.rstrip!
      if body == 'end'
        @errors << Diagnostic.new(location(first, @scanner.pos), 'explicit end')
        return finish_line(nil)
      end

      joined = join_script(body, first, start + 1)
      span = location(first, @scanner.pos)
      diagnose_else(siblings, span, joined) if body.match?(/\Aelse\b/)
      ControlNode.new(span, parse_nested_body, start, 1, joined)
    end

    def join_script(body, first, operator_end)
      if body == '|' && first > operator_end
        continue_script(' |').lstrip
      elsif body.end_with?(',', ' |')
        continue_script(body)
      end
    end

    def parse_text_content(tag, text_operator, first, last, body)
      opened_by_pipe = (tag || text_operator) && body.rstrip == '|' && @scanner.after_space?(first)
      parse_text(body, first, last, text_operator, multiline: opened_by_pipe || pipe?(body.rstrip))
    end

    def diagnose_else(siblings, span, joined)
      return unless ControlNode.continuation?(joined || span.slice.rstrip)
      return if siblings.reverse_each.any?(ScriptNode)

      first = span.start_byte_offset
      @errors << Diagnostic.new(location(first, first + 4), 'unexpected else')
    end

    def parse_text_operator(tag)
      start = @scanner.pos
      return location(start, @scanner.pos) if !tag && @scanner.skip(/\\/)
      return unless @scanner.skip(/[!&]?==|[!&](?= |#\{)/) || (tag && @scanner.skip(/[!&](?![=~])/))

      operator = location(start, @scanner.pos)
      @scanner.skip(/[ \t]*/)
      operator
    end

    def unsupported?(body, marker, tag, spaced)
      return body.start_with?('=') if marker

      return !spaced && unsupported_tag_content?(body, tag) if tag
      return true if body.start_with?('%', ':', '.')

      body.empty? || body.start_with?("\t")
    end

    def unsupported_tag_content?(body, tag)
      return true if body.start_with?('[')

      body.start_with?('#', '(', '.', '{') && !tag.slice.end_with?(')', '<', '>', ']', '}')
    end

    def parse_doctype(start)
      @scanner.skip(/[ \t]*/)
      first = @scanner.pos
      length = @scanner.scan(/[^\r\n]*/).rstrip.bytesize
      type = location(first, first + length) if length.positive?
      DoctypeNode.new(location(start, @scanner.pos), type)
    end

    def parse_comment(start, line)
      multiline = pipe?(line.rstrip)
      last = multiline ? continued_end(@scanner.pos) : @scanner.pos
      span = location(start, last)
      condition, prefix_length = comment_condition(span.slice)
      first = start + prefix_length
      text = @source.text.byteslice(first...last)
      content = InterpolatedTextNode.new(location(first, last), interpolations(text, first).freeze, multiline:) if text.match?(Interpolations::OPENING)
      empty = HtmlCommentNode.normalize_text(text, multiline).empty?
      body = empty ? parse_nested_body : finish_line(EMPTY_BODY)
      HtmlCommentNode.new(span, body, content, condition:, text:, multiline:)
    end

    def comment_condition(slice)
      prefix = slice.match(COMMENT_PREFIX)
      opening = prefix.end(0) - 1 if prefix
      closing = opening && balanced_bracket_end(slice, opening)
      return [nil, slice.match(COMMENT_MARKER).end(0)] unless closing

      trailer = slice.byteslice(closing..).match(COMMENT_CONDITION_TRAILER).end(0)
      [slice.byteslice(prefix.begin(1)...closing), closing + trailer]
    end

    def balanced_bracket_end(slice, opening)
      depth = 0
      offset = opening
      slice.byteslice(opening..).each_char do |char|
        depth += 1 if char == '['
        depth -= 1 if char == ']'
        offset += char.bytesize
        return offset if depth.zero?
      end
      nil
    end

    def parse_filter(span, name)
      name = name.downcase
      expressions = INTERPOLATING_FILTERS.include?(name) ? interpolations(span.slice, span.start_byte_offset) : []
      FilterNode.new(span, name, expressions, indentation: @scanner.indentation, body_indentation: @scanner.child_indentation)
    end

    def continued_end(last)
      last = @scanner.pos while @scanner.next_script_line(pipe_only: true)
      last
    end

    def parse_text(text, first, last, operator, multiline:)
      if multiline
        last = continued_end(last)
        text = @source.text.byteslice(first...last)
      end
      span = location(first, last)
      return TextNode.new(span, operator, multiline:) unless text.match?(Interpolations::OPENING)

      InterpolatedTextNode.new(span, interpolations(text, first).freeze, operator, multiline:)
    end

    def interpolations(text, first)
      parts = []
      offset = 0
      while (opening = text.byteindex(Interpolations::OPENING, offset))
        slashes = 0
        slashes += 1 while opening > slashes && text.getbyte(opening - slashes - 1) == 92
        if slashes.odd?
          offset = opening + 2
          next
        end

        length = RubyScanner.interpolation_length(text, opening)
        unless length
          @errors << Diagnostic.new(location(first + opening, first + text.bytesize), 'unclosed interpolation')
          break
        end

        offset = opening + length
        parts << InterpolationNode.new(location(first + opening, first + offset))
      end
      parts
    end

    # A comma consumes the next nonblank line. A pipe only joins other
    # pipe-terminated lines. Leave the next Haml sibling for the outer parser.
    def continue_script(line)
      return unless pipe?(line) || comma?(line)

      code = +''
      loop do
        if pipe?(line)
          code << line.chop
          following = @scanner.next_script_line(pipe_only: true)
          if following
            line = following
            next
          end
          code.rstrip!
          break unless comma?(code)
        else
          code << line
          break unless comma?(line)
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

    def pipe?(line)
      PipeContinuations.marker?(line)
    end

    def comma?(line)
      line.end_with?(',') && line.bytesize > 1 && !line.match?(/(?:\A|\W)\?,\z|\?\\,\z/)
    end
  end
end
