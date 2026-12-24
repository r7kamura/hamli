# frozen_string_literal: true

require 'prism'
require 'strscan'
require_relative 'nodes'

module Hamli
  # A deliberately small grammar. Never evaluate template expressions.
  class Parser
    def call(text)
      @source = Source.new(text)
      @errors = []
      @scanner = StringScanner.new(@source.text)
      root = Document.new(location(0, text.bytesize), [])
      @parents = [root]
      @unit = nil
      @previous = nil
      parse_line until @scanner.eos?
      Result.new(root, @errors)
    end

    private

    def location(first, last)
      Location.new(@source, first, last)
    end

    def parse_line
      indent = @scanner.skip(/ */)
      return if @scanner.skip(/\r?\n|\r/) || @scanner.eos?

      start = @scanner.pos
      parent = parent_at(indent)
      unless parent
        @scanner.skip(/[^\n]*\n?/)
        @errors << Diagnostic.new(location(start, @scanner.pos), 'unexpected indentation')
        @previous = nil
        return
      end

      @previous = if @scanner.skip(/-#[^\r\n]*/)
                    parent.body << HamlCommentNode.new(flat_location(start, indent))
                    nil
                  elsif @scanner.skip(/:(\w+)[ \t]*(?=\r|\n|\z)/)
                    name = @scanner[1]
                    parent.body << FilterNode.new(flat_location(start, indent), name)
                    nil
                  elsif @scanner.skip(%r{/[^\r\n]*})
                    comment = HtmlCommentNode.new(location(start, @scanner.pos), [])
                    parent.body << comment
                    comment
                  elsif @scanner.skip(/!!![^\r\n]*/)
                    parent.body << DoctypeNode.new(location(start, @scanner.pos))
                    nil
                  else
                    parse_content(parent, start)
                  end
      @scanner.skip(/\r?\n|\r/)
    end

    # Treat the entire filter or silent block as text. Its contents may not be valid Haml.
    def flat_location(start, indent)
      finish = @scanner.pos
      while @scanner.skip(/\r?\n|\r/)
        spaces = @scanner.skip(/ */)
        break if @scanner.eos?
        next if @scanner.match?(/[\r\n]/)
        break if spaces <= indent

        @unit ||= spaces - indent
        break if spaces < indent + @unit

        @scanner.skip(/[^\r\n]*/)
        finish = @scanner.pos
      end
      @scanner.pos = finish
      location(start, finish)
    end

    def parent_at(indent)
      @unit ||= indent if indent.positive?
      return if @unit && (indent % @unit).positive?

      depth = @unit ? indent / @unit : 0
      if depth == @parents.length && @previous
        @parents << @previous
      elsif depth >= @parents.length
        return
      else
        @parents.pop while @parents.length > depth + 1
      end
      @parents.last
    end

    def parse_content(parent, start)
      tag = parse_tag(start)
      if tag
        parent.body << tag
        if tag.self_closing_location
          @scanner.skip(/[ \t]*/)
          return if @scanner.match?(/[\r\n]|\z/)

          first = @scanner.pos
          @scanner.skip(/[^\r\n]*/)
          @errors << Diagnostic.new(location(first, @scanner.pos), 'self-closing tag cannot have content')
          return
        end

        parent = tag
        return tag if @scanner.match?(/\r?\n|\r|\z/)

        spaced = @scanner.skip(/ +/)
        return tag if spaced && @scanner.match?(/[\r\n]|\z/)
      end
      operator_offset = @scanner.pos
      marker = @scanner.scan(tag ? /[!&]?[=~]/ : /[!&]?[=~]|-/) unless spaced
      @scanner.skip(/ +/) if marker
      first = @scanner.pos
      @scanner.skip(/[^\r\n]*/)
      last = @scanner.pos
      if marker && first == last
        @errors << Diagnostic.new(location(operator_offset, operator_offset + marker.bytesize), 'expected Ruby expression')
        return
      end

      body = @scanner.matched
      if unsupported?(body, marker) || (tag && !spaced && !marker) || (!tag && !marker && body.start_with?('%', ':'))
        @errors << Diagnostic.new(location(operator_offset, last), 'unsupported syntax')
        return
      end

      if marker
        body.rstrip!
        joined = continue_script(body) if body.end_with?(',', ' |')
        span = location(first, @scanner.pos)
        node = (marker == '-' ? ControlNode : OutputNode).new(span, [], operator_offset, marker.bytesize, joined)
        parent.body << node
        node
      else
        parent.body << parse_text(body, first, last)
        nil
      end
    end

    def unsupported?(body, marker)
      return body.start_with?('=', '#') if marker

      body.empty? || body.start_with?("\t")
    end

    def parse_text(text, first, last)
      span = location(first, last)
      return TextNode.new(span) unless text.include?('#{')

      parts = []
      offset = 0
      while (opening = text.byteindex('#{', offset))
        slashes = 0
        slashes += 1 while opening > slashes && text.getbyte(opening - slashes - 1) == 92
        if slashes.odd?
          offset = opening + 2
          next
        end

        length = closing_brace_end(text.byteslice((opening + 1)..))
        unless length
          @errors << Diagnostic.new(location(first + opening, last), 'unclosed interpolation')
          break
        end

        offset = opening + 1 + length
        parts << InterpolationNode.new(location(first + opening, first + offset))
      end
      InterpolatedTextNode.new(span, parts)
    end

    # A comma consumes the next nonblank line. A pipe only joins other
    # pipe-terminated lines. Leave the next Haml sibling for the outer parser.
    def continue_script(line)
      return unless pipe?(line) || comma?(line)

      code = +''
      loop do
        if pipe?(line)
          code << line.chop
          following = next_script_line(pipe_only: true)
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

        line = next_script_line
        unless line
          @errors << Diagnostic.new(location(@scanner.pos, @scanner.pos), 'expected Ruby continuation')
          break
        end
        code << ' '
      end
      code
    end

    def next_script_line(pipe_only: false)
      position = @scanner.pos
      while @scanner.skip(/\r?\n|\r/)
        line = @scanner.scan(/[^\r\n]*/).strip
        next if line.empty?
        return line unless pipe_only && !pipe?(line)

        break
      end
      @scanner.pos = position
      nil
    end

    def pipe?(line)
      line.end_with?(' |') && !line.match?(/do\s*\|[^|]*\s\|\z/)
    end

    def comma?(line)
      line.end_with?(',') && line.bytesize > 1 && !line.match?(/(?:\A|\W)\?,\z|\?\\,\z/)
    end

    # Haml accepts arguments such as { defaults, title: title }. Lex them
    # as a call, counting the original opening brace separately.
    def closing_brace_end(fragment)
      depth = 1
      Prism.lex(fragment.sub('{', 'a(')).value.each do |token,|
        case token.type
        when :BRACE_LEFT, :BRACE_LEFT_HASH, :BRACE_LEFT_ARGUMENT, :LAMBDA_BEGIN, :EMBEXPR_BEGIN
          depth += 1
        when :BRACE_RIGHT, :EMBEXPR_END
          depth -= 1
          # The synthetic prefix is one byte longer than the original.
          return token.location.end_offset - 1 if depth.zero?
        end
      end
      nil
    end

    def parse_hash_attributes
      start = @scanner.pos
      text = @source.text
      additional_lines = 1
      limit = text.byteindex("\n", start) || text.bytesize
      loop do
        length = closing_brace_end(text.byteslice(start...limit))
        if length
          @scanner.pos = start + length
          return HashAttributesNode.new(location(start, @scanner.pos))
        end
        return if limit == text.bytesize

        # Expand the input geometrically for long multiline expressions.
        additional_lines.times do
          limit = text.byteindex("\n", limit + 1) || text.bytesize
          break if limit == text.bytesize
        end
        additional_lines *= 2
      end
    end

    def parse_html_attributes
      start = @scanner.pos
      @scanner.skip(/\(/)
      loop do
        @scanner.skip(/\s*/)
        return HtmlAttributesNode.new(location(start, @scanner.pos)) if @scanner.skip(/\)/)
        break unless @scanner.skip(/[-:@#\w.]+/)
        next unless @scanner.skip(/\s*=\s*/)

        quote = @scanner.scan(/['"]/)
        break unless quote ? consume_attribute_string?(quote) : @scanner.skip(/(?:@@?|\$)?\w+/)
      end

      @scanner.pos = start
      nil
    end

    def consume_attribute_string?(quote)
      until @scanner.eos?
        if (delimiter = @scanner.scan(/['"]/))
          return true if delimiter == quote

          next
        end
        next if @scanner.skip(/\\./)

        if @scanner.skip(/#(?=\{)/)
          length = closing_brace_end(@scanner.check(/[^\r\n]*/))
          return false unless length

          @scanner.pos += length
        elsif !@scanner.skip(/[^'"\r\n\\#]+|#/)
          return false
        end
      end
      false
    end

    def parse_attribute_groups(attributes)
      if @scanner.match?(/\{/)
        first = parse_hash_attributes
        second = parse_html_attributes if first && @scanner.match?(/\(/)
      elsif @scanner.match?(/\(/)
        first = parse_html_attributes
        second = parse_hash_attributes if first && @scanner.match?(/\{/)
      end
      attributes << first if first
      attributes << second if second
    end

    def parse_tag(start)
      name = @scanner[1] if @scanner.skip(/%([\w:-]+)/)
      return unless name || @scanner.match?(/[.#][\w-]/)

      attributes = []
      while @scanner.skip(/([.#])([\w-]+)/)
        attributes << AttributeNode.new(location(@scanner.pos - @scanner.matched_size, @scanner.pos),
                                        @scanner[1] == '.' ? :class : :id, @scanner[2])
      end
      parse_attribute_groups(attributes)
      whitespace_control = location(@scanner.pos - @scanner.matched_size, @scanner.pos) if @scanner.skip(/<>|><|[<>]/)
      slash = location(@scanner.pos - 1, @scanner.pos) if @scanner.skip(%r{/})
      TagNode.new(location(start, @scanner.pos), name || 'div', attributes, [], slash, whitespace_control)
    end
  end
end
