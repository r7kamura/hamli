# frozen_string_literal: true

module Hamli
  class AttributeParser
    def initialize(source, scanner, errors)
      @source = source
      @scanner = scanner
      @errors = errors
    end

    def parse
      attributes = []
      while @scanner.skip(/([.#])([\w:@-]+)/)
        type = @scanner[1] == '.' ? ClassNode : IdNode
        attributes << type.new(location(@scanner.pos - @scanner.matched_size, @scanner.pos), @scanner[2])
      end
      parse_attribute_groups(attributes)
      attributes
    end

    private

    def location(first, last)
      Location.new(@source, first, last)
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
  end
end
