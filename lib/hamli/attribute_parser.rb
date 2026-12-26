# frozen_string_literal: true

module Hamli
  class AttributeParser
    def initialize(source, scanner)
      @source = source
      @scanner = scanner
    end

    def parse_into(attributes)
      while @scanner.skip(/([.#])([\w:@-]+)/)
        type = @scanner[1] == '.' ? ClassNode : IdNode
        attributes << type.new(location(@scanner.pos - @scanner.matched_size, @scanner.pos), @scanner[2])
      end
      parse_attribute_groups(attributes)
    end

    private

    def parse_attribute_groups(attributes)
      hash_group = html_group = object_reference = nil
      while (opening = @scanner.check(/[{(\[]/))
        case opening
        when '{'
          break if hash_group

          group = hash_group = parse_hash_attributes
        when '('
          break if html_group

          group = html_group = retry_with_masked_pipes { |scanner| parse_html_attributes(scanner) }
        when '['
          break if object_reference

          group = object_reference = retry_with_masked_pipes { |scanner| parse_object_reference(scanner) }
        end
        return group if group.is_a?(Diagnostic)

        attributes << group
      end
      nil
    end

    def hash_location(start, text)
      finish = RubyScanner.hash_end_byte_offset(text, start)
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

    def retry_with_masked_pipes
      start = @scanner.pos
      result = yield @scanner
      return result unless result.is_a?(Diagnostic)

      retry_scanner = Scanner.new(pipe_continuations.masked_text)
      retry_scanner.pos = start
      result = yield retry_scanner
      @scanner.pos = result.is_a?(Diagnostic) ? start : retry_scanner.pos
      result
    end

    def parse_html_attributes(scanner)
      start = scanner.pos
      attributes = []
      scanner.skip(/\(/)
      loop do
        scanner.skip(/\s*/)
        return HtmlAttributesNode.new(location(start, scanner.pos), attributes) if scanner.skip(/\)/)

        return Diagnostic.new(location(start, start + 1), 'unclosed attribute list') if scanner.eos?

        attribute = parse_html_attribute(scanner)
        return Diagnostic.new(location(scanner.pos, scanner.pos), 'invalid attribute list') unless attribute

        attributes << attribute
      end
    end

    def parse_html_attribute(scanner)
      start = scanner.pos
      return unless scanner.skip(/[-:@#\w.]+/)

      name = location(start, scanner.pos)
      scanner.skip(/\s*/)
      return HtmlAttributeNode.new(name, nil, nil) unless scanner.skip(/=/)

      operator = location(scanner.pos - 1, scanner.pos)
      scanner.skip(/[ \t]*/)
      value = parse_attribute_value(scanner)
      HtmlAttributeNode.new(name, operator, value) if value
    end

    def parse_attribute_value(scanner)
      start = scanner.pos
      quote = scanner.scan(/['"]/)
      return parse_attribute_string(scanner, start, quote) if quote
      return unless scanner.skip(/(?:@@?|\$)?\w+/)

      RubyExpressionNode.new(location(start, scanner.pos))
    end

    def parse_attribute_string(scanner, start, quote)
      expressions = []
      until scanner.eos?
        if (delimiter = scanner.scan(/['"]/))
          next unless delimiter == quote

          span = location(start, scanner.pos)
          return expressions.empty? ? StringNode.new(span) : InterpolatedStringNode.new(span, expressions)
        end
        next if scanner.skip(/\\./)

        if scanner.skip(/#(?=\{)/)
          length, trailing_comment = RubyScanner.braced_expression_scan(scanner.check(/[^\r\n]*/))
          return unless length

          first = scanner.pos - 1
          scanner.pos += length
          expressions << InterpolationNode.new(location(first, scanner.pos), trailing_comment:)
        elsif !scanner.skip(/[^'"\r\n\\#]+|#/)
          return
        end
      end
      nil
    end

    def parse_object_reference(scanner)
      start = scanner.pos
      fragment = scanner.check(/[^\r\n]*/)
      length = RubyScanner.object_reference_bytesize(fragment)
      return Diagnostic.new(location(start, start + 1), 'unclosed object reference') unless length
      return Diagnostic.new(location(start, start + length), 'invalid object reference') unless RubyScanner.valid?(fragment.byteslice(0, length))

      scanner.pos = start + length
      ObjectReferenceNode.new(location(start, scanner.pos))
    end

    def location(start_byte_offset, end_byte_offset)
      Location.new(@source, start_byte_offset, end_byte_offset)
    end
  end
end
