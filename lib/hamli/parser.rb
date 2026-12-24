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
                    parse_comment(parent, start, indent)
                  elsif @scanner.skip(/!!![^\r\n]*/)
                    parent.body << DoctypeNode.new(location(start, @scanner.pos))
                    nil
                  else
                    parse_content(parent, start)
                  end
      @scanner.skip(/\r?\n|\r/)
    end

    # Treat the entire silent block as text. Its contents may not be valid Haml.
    def parse_comment(parent, start, indent)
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
      parent.body << HamlCommentNode.new(location(start, finish))
      nil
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
      end
      operator_offset = @scanner.pos
      marker = @scanner.scan(tag ? /=/ : /[=-]/) unless spaced
      @scanner.skip(/ +/) if marker
      first = @scanner.pos
      @scanner.skip(/[^\r\n]*/)
      last = @scanner.pos
      if marker && first == last
        @errors << Diagnostic.new(location(operator_offset, operator_offset + 1), 'expected Ruby expression')
        return
      end

      body = @scanner.matched
      if unsupported?(body, marker) || (tag && !spaced && !marker)
        @errors << Diagnostic.new(location(operator_offset, last), 'unsupported syntax')
        return
      end

      if marker
        body.rstrip!
        joined = continue_script(body) if body.end_with?(',', ' |')
        span = location(first, @scanner.pos)
        node = (marker == '=' ? OutputNode : ControlNode).new(span, [], operator_offset, joined)
        parent.body << node
        node
      else
        parent.body << TextNode.new(location(first, last))
        nil
      end
    end

    def unsupported?(body, marker)
      return body.start_with?('=', '#') if marker
      return true if body.empty? || body.include?('#{')

      body.match?(%r{\A[!%&~:/\\\t<>]})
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
    def hash_attributes_end(fragment)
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
        length = hash_attributes_end(text.byteslice(start...limit))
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

    def parse_tag(start)
      name = @scanner[1] if @scanner.skip(/%([\w:-]+)/)
      return unless name || @scanner.match?(/[.#][\w-]/)

      attributes = []
      while @scanner.skip(/([.#])([\w-]+)/)
        attributes << AttributeNode.new(location(@scanner.pos - @scanner.matched_size, @scanner.pos),
                                        @scanner[1] == '.' ? :class : :id, @scanner[2])
      end
      if @scanner.match?(/\{/)
        group = parse_hash_attributes
        attributes << group if group
      end
      slash = location(@scanner.pos - 1, @scanner.pos) if @scanner.skip(%r{/})
      TagNode.new(location(start, @scanner.pos), name || 'div', attributes, [], slash)
    end
  end
end
