# frozen_string_literal: true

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

      if unsupported?(@scanner.matched, marker) || (tag && !spaced && !marker)
        @errors << Diagnostic.new(location(operator_offset, last), 'unsupported syntax')
        return
      end

      span = location(first, last)
      if marker
        node = (marker == '=' ? OutputNode : ControlNode).new(span, [], operator_offset)
        parent.body << node
        node
      else
        parent.body << TextNode.new(span)
        nil
      end
    end

    def unsupported?(body, marker)
      return true if body.empty? || body.include?('#{')
      return body.end_with?(',', ' |') || body.start_with?('=', '#') if marker

      body.match?(%r{\A[!%&~:/\\\t<>]})
    end

    def parse_tag(start)
      name = @scanner[1] if @scanner.skip(/%([\w:-]+)/)
      return unless name || @scanner.match?(/[.#][\w-]/)

      attributes = []
      while @scanner.skip(/([.#])([\w-]+)/)
        attributes << AttributeNode.new(location(@scanner.pos - @scanner.matched_size, @scanner.pos),
                                        @scanner[1] == '.' ? :class : :id, @scanner[2])
      end
      slash = location(@scanner.pos - 1, @scanner.pos) if @scanner.skip(%r{/})
      TagNode.new(location(start, @scanner.pos), name || 'div', attributes, [], slash)
    end
  end
end
