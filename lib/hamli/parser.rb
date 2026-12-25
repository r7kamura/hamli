# frozen_string_literal: true

module Hamli
  class Parser
    COMMENT_CONDITION_TRAILER = /\A\s*#{PipeContinuations::LINE_BREAK}?/
    COMMENT_MARKER = %r{\A/\s*#{PipeContinuations::LINE_BREAK}?\s*#{PipeContinuations::LINE_BREAK}?}
    COMMENT_PREFIX = %r{\A/\s*#{PipeContinuations::LINE_BREAK}?(!?)\[}
    INTERPOLATING_FILTERS = %w[cdata coffee coffeescript css escaped javascript less markdown plain preserve sass scss].freeze

    def call(text)
      @source = Source.new(text)
      @errors = []
      @scanner = Scanner.new(@source.text)
      @scanner.skip_byte_order_mark
      @pipe_continuations = nil
      @unit = nil
      @tabs = nil
      body = []
      if unsupported_encoding?
        report_unsupported_encoding
      elsif @source.text.valid_encoding?
        @line_depth = read_depth
        parse_body(body, 0)
      else
        report_invalid_encoding(text)
      end
      root = Document.new(location(0, text.bytesize), body.freeze)
      ParseResult.new(root, @errors)
    end

    private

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

    def parse_body(body, depth)
      while @line_depth
        if @line_depth == :invalid || @line_depth > depth
          reject_indentation
          next
        end
        break if @line_depth < depth

        error_count = @errors.size
        node = parse_line(body)
        @scanner.skip_line_break
        @line_depth = read_depth
        next unless node

        body << node
        next unless node.is_a?(ContainerNode)

        container = inline_script(node) || node
        if @line_depth == depth + 1 && accepts_children?(container, error_count)
          diagnose_output_nesting(container) if container.is_a?(OutputNode)
          parse_body(container.body, depth + 1)
        end
        container.body.freeze
        node.body.freeze unless container.equal?(node)
      end
    end

    def inline_script(node)
      node.body.first if node.is_a?(TagNode) && node.body.first.is_a?(ScriptNode)
    end

    def accepts_children?(node, error_count)
      case node
      when TagNode
        node.body.empty? && !node.self_closing? && @errors.size == error_count
      when HtmlCommentNode
        node.text.empty?
      when ScriptNode
        true
      end
    end

    def read_depth
      width = @scanner.read_indentation
      return :invalid if width == :mixed
      return width if width.nil? || width.zero?

      tabs = @source.text.getbyte(@scanner.pos - width) == 9
      @tabs = tabs if @tabs.nil?
      @unit ||= width
      return :invalid if @tabs != tabs || (width % @unit).positive?

      width / @unit
    end

    def reject_indentation
      start = @scanner.pos
      @scanner.skip_line_content
      @scanner.skip_line_break
      @errors << Diagnostic.new(location(start, @scanner.pos), 'unexpected indentation')
      @line_depth = read_depth
    end

    def parse_line(siblings)
      start = @scanner.pos
      if @scanner.skip(/-#[^\r\n]*/)
        HamlCommentNode.new(flat_location(start, @line_depth * @unit.to_i))
      elsif @scanner.skip(/:(\w+)[ \t]*(?=\r|\n|\z)/)
        name = @scanner[1]
        indent = @line_depth * @unit.to_i
        parse_filter(flat_location(start, indent), name, indent)
      elsif (line = @scanner.scan(%r{/[^\r\n]*}))
        parse_comment(start, line)
      elsif @scanner.skip(/!!!/)
        parse_doctype(start)
      else
        parse_tag(start) || parse_content(siblings:)
      end
    end

    # Treat the entire filter or silent block as text. Its contents may not be valid Haml.
    def flat_location(start, indent)
      finish = @scanner.pos
      while @scanner.skip_line_break
        spaces = @scanner.skip(/[ \t]*/)
        break if @scanner.eos?
        next if @scanner.match?(/[\r\n]/)
        break if spaces <= indent

        @tabs = @source.text.getbyte(@scanner.pos - spaces) == 9 if @tabs.nil?
        @unit ||= spaces - indent
        break if spaces < indent + @unit

        width = indent + @unit
        first = @scanner.pos - spaces
        prefix = @source.text.byteslice(first, width)
        @errors << Diagnostic.new(location(first, first + width), 'unexpected indentation') unless prefix == (@tabs ? "\t" : ' ') * width
        @scanner.skip_line_content
        finish = @scanner.pos
      end
      @scanner.pos = finish
      location(start, finish)
    end

    def diagnose_output_nesting(node)
      return unless RubyScanner.valid?(node.ruby_source)

      @errors << Diagnostic.new(node.location, 'cannot nest content under an output expression')
    end

    def parse_tag(start)
      error_count = @errors.size
      tag = parse_tag_header(start)
      return unless tag

      if @errors.size > error_count
        @scanner.skip_line_content
      elsif tag.self_closing?
        finish_self_closing_tag
      elsif !@scanner.end_of_line?
        content = parse_inline_content(tag)
        tag.body << content if content
      end
      tag
    end

    def parse_inline_content(tag)
      spaced = @scanner.skip(/[ \t]+/)
      @scanner.skip_closing_pipe if spaced
      parse_content(tag, spaced:) unless spaced && @scanner.end_of_line?
    end

    def finish_self_closing_tag
      @scanner.skip_closing_pipe if @scanner.skip(/[ \t]+/)
      return if @scanner.end_of_line?

      first = @scanner.pos
      @scanner.skip_line_content
      @errors << Diagnostic.new(location(first, @scanner.pos), 'self-closing tag cannot have content')
      nil
    end

    def parse_content(tag = nil, spaced: false, siblings: nil)
      text_operator = parse_text_operator(tag) unless spaced
      operator_offset = @scanner.pos
      marker = @scanner.scan(tag ? /[!&]?[=~]/ : /[!&]?[=~]|-/) unless spaced || text_operator
      @scanner.skip(/[ \t]+/) if marker
      first = @scanner.pos
      @scanner.skip_line_content
      last = @scanner.pos
      if marker && marker != '-' && first == last
        @errors << Diagnostic.new(location(operator_offset, operator_offset + marker.bytesize), 'expected Ruby expression')
        return
      end

      body = @scanner.matched
      if !tag && !marker && !text_operator && body.start_with?('#') && !body.match?(/\A#[{@$]/)
        @errors << Diagnostic.new(location(first, first + 1), 'expected ID after #')
        return
      end

      if !text_operator && unsupported?(body, marker, tag, spaced)
        @errors << Diagnostic.new(location(operator_offset, last), 'unsupported syntax')
        return
      end

      if marker
        node = parse_ruby_content(marker, operator_offset, first, last, body)
        diagnose_else(siblings, node) if marker == '-' && body.match?(/\Aelse\b/)
        node
      else
        parse_text_content(tag, text_operator, first, last, body)
      end
    end

    def parse_ruby_content(marker, operator_offset, first, last, body)
      body.rstrip!
      if marker == '-' && body == 'end'
        @errors << Diagnostic.new(location(first, last), 'explicit end')
        return
      end

      joined = if body == '|' && first > operator_offset + marker.bytesize
                 continue_script(' |').lstrip
               elsif body.end_with?(',', ' |')
                 continue_script(body)
               end
      span = location(first, @scanner.pos)
      (marker == '-' ? ControlNode : OutputNode).new(span, [], operator_offset, marker.bytesize, joined)
    end

    def parse_text_content(tag, text_operator, first, last, body)
      opened_by_pipe = (tag || text_operator) && body.rstrip == '|' && @scanner.after_space?(first)
      parse_text(body, first, last, text_operator, multiline: opened_by_pipe || pipe?(body.rstrip))
    end

    def diagnose_else(siblings, node)
      return unless node.continuation?
      return if siblings.reverse_each.any?(ScriptNode)

      first = node.location.start_byte_offset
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
      HtmlCommentNode.new(span, [], content, condition:, text:, multiline:)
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

    def parse_filter(span, name, indentation)
      name = name.downcase
      expressions = INTERPOLATING_FILTERS.include?(name) ? interpolations(span.slice, span.start_byte_offset) : []
      FilterNode.new(span, name, expressions, indentation:, body_indentation: indentation + @unit.to_i)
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

    def hash_location(start, text)
      finish = RubyScanner.hash_end(text, start)
      location(start, finish) if finish
    end

    def parse_hash_attributes
      start = @scanner.pos
      span = hash_location(start, @source.text)
      return hash_attributes(span) if span && !PipeContinuations.candidate?(span.slice)

      joined_span = hash_location(start, pipe_continuations.masked_text)
      return Diagnostic.new(location(start, start + 1), 'unclosed attribute hash') unless span || joined_span
      return hash_attributes(span) unless joined_span

      joined_source = pipe_continuations.join(joined_span)
      return hash_attributes(span) if span && ruby_operators_only?(span.slice, joined_source)

      hash_attributes(joined_span, joined_source)
    end

    def hash_attributes(span, joined_source = nil)
      @scanner.pos = span.end_byte_offset
      HashAttributesNode.new(span, joined_source)
    end

    def ruby_operators_only?(source, joined_source)
      joined_source.include?("\n") && !RubyScanner.hash_arguments?(joined_source) && RubyScanner.hash_arguments?(source)
    end

    def pipe_continuations
      @pipe_continuations ||= PipeContinuations.new(@source.text)
    end

    def retry_with_joined_lines
      result = yield
      return result unless result.is_a?(Diagnostic)

      original_scanner = @scanner
      @scanner = Scanner.new(pipe_continuations.masked_text)
      @scanner.pos = original_scanner.pos
      result = yield
      original_scanner.pos = @scanner.pos
      @scanner = original_scanner
      result
    end

    def parse_html_attributes
      start = @scanner.pos
      attributes = []
      @scanner.skip(/\(/)
      loop do
        @scanner.skip(/\s*/)
        return HtmlAttributesNode.new(location(start, @scanner.pos), attributes) if @scanner.skip(/\)/)

        if @scanner.eos?
          @scanner.pos = start
          return Diagnostic.new(location(start, start + 1), 'unclosed attribute list')
        end

        attribute = parse_html_attribute
        break unless attribute

        attributes << attribute
      end

      position = @scanner.pos
      @scanner.pos = start
      Diagnostic.new(location(position, position), 'invalid attribute list')
    end

    def parse_html_attribute
      start = @scanner.pos
      return unless @scanner.skip(/[-:@#\w.]+/)

      name = location(start, @scanner.pos)
      @scanner.skip(/\s*/)
      return HtmlAttributeNode.new(name, nil, nil) unless @scanner.skip(/=/)

      operator = location(@scanner.pos - 1, @scanner.pos)
      @scanner.skip(/[ \t]*/)
      value = parse_attribute_value
      HtmlAttributeNode.new(name, operator, value) if value
    end

    def parse_attribute_value
      start = @scanner.pos
      quote = @scanner.scan(/['"]/)
      return parse_attribute_string(start, quote) if quote
      return unless @scanner.skip(/(?:@@?|\$)?\w+/)

      RubyExpressionNode.new(location(start, @scanner.pos))
    end

    def parse_attribute_string(start, quote)
      expressions = []
      until @scanner.eos?
        if (delimiter = @scanner.scan(/['"]/))
          next unless delimiter == quote

          span = location(start, @scanner.pos)
          return expressions.empty? ? StringNode.new(span) : InterpolatedStringNode.new(span, expressions)
        end
        next if @scanner.skip(/\\./)

        if @scanner.skip(/#(?=\{)/)
          length = RubyScanner.closing_brace_end(@scanner.check(/[^\r\n]*/))
          return unless length

          first = @scanner.pos - 1
          @scanner.pos += length
          expressions << InterpolationNode.new(location(first, @scanner.pos))
        elsif !@scanner.skip(/[^'"\r\n\\#]+|#/)
          return
        end
      end
      nil
    end

    def parse_object_reference
      start = @scanner.pos
      fragment = @scanner.check(/[^\r\n]*/)
      length = RubyScanner.object_reference_length(fragment)
      return Diagnostic.new(location(start, start + 1), 'unclosed object reference') unless length
      return Diagnostic.new(location(start, start + length), 'invalid object reference') unless RubyScanner.valid?(fragment.byteslice(0, length))

      @scanner.pos = start + length
      ObjectReferenceNode.new(location(start, @scanner.pos))
    end

    def parse_attribute_groups(attributes)
      hash_group = html = reference = nil
      while @scanner.match?(/[{(\[]/)
        group = if !hash_group && @scanner.match?(/\{/)
                  hash_group = parse_hash_attributes
                elsif !html && @scanner.match?(/\(/)
                  html = retry_with_joined_lines { parse_html_attributes }
                elsif !reference && @scanner.match?(/\[/)
                  reference = retry_with_joined_lines { parse_object_reference }
                end
        if group.is_a?(Diagnostic)
          @errors << group
          break
        end
        break unless group

        attributes << group
      end
    end

    def parse_tag_header(start)
      name = @scanner[1] if @scanner.skip(/%([\w:-]+)/)
      return unless name || @scanner.match?(/[.#][\w:@-]/)
      return if !name && @scanner.match?(Interpolations::VARIABLE)

      attributes = []
      while @scanner.skip(/([.#])([\w:@-]+)/)
        type = @scanner[1] == '.' ? ClassNode : IdNode
        attributes << type.new(location(@scanner.pos - @scanner.matched_size, @scanner.pos), @scanner[2])
      end
      parse_attribute_groups(attributes)
      whitespace_control = location(@scanner.pos - @scanner.matched_size, @scanner.pos) if @scanner.skip(/<>|><|[<>]/)
      slash = location(@scanner.pos - 1, @scanner.pos) if @scanner.skip(%r{/})
      TagNode.new(location(start, @scanner.pos), name || 'div', attributes, [], slash, whitespace_control)
    end
  end
end
