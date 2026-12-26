# frozen_string_literal: true

require 'prism'

module Hamli
  class RubyScanner
    BRACE_DEPTH_CHANGES = {
      BRACE_LEFT: 1, BRACE_LEFT_ARGUMENT: 1, BRACE_LEFT_HASH: 1, BRACE_RIGHT: -1,
      EMBEXPR_BEGIN: 1, EMBEXPR_END: -1, LAMBDA_BEGIN: 1
    }.freeze
    BRACKET_DEPTH_CHANGES = { BRACKET_LEFT: 1, BRACKET_LEFT_ARRAY: 1, BRACKET_RIGHT: -1 }.freeze
    COMMENT_TOKENS = %i[COMMENT EMBDOC_END].freeze

    def self.valid?(source)
      ::Prism.parse_success?(source)
    end

    def self.object_reference_bytesize(fragment)
      closing_delimiter_byte_offset(fragment, BRACKET_DEPTH_CHANGES, initial_depth: 0)
    end

    def self.hash_arguments?(source)
      valid?("a(#{source[1...-1]}\n)")
    end

    def self.hash_end_byte_offset(text, start)
      additional_lines = 1
      limit = text.byteindex("\n", start) || text.bytesize
      loop do
        length = braced_expression_bytesize(text.byteslice(start...limit))
        return start + length if length
        return if limit == text.bytesize

        # Expand the input geometrically for long multiline expressions.
        additional_lines.times do
          limit = text.byteindex("\n", limit + 1) || text.bytesize
          break if limit == text.bytesize
        end
        additional_lines *= 2
      end
    end

    def self.interpolation_bytesize(text, opening)
      interpolation_scan(text, opening)&.first
    end

    def self.interpolation_scan(text, opening)
      return [text.byteslice(opening..)[Interpolations::VARIABLE].bytesize, nil] unless text.getbyte(opening + 1) == '{'.ord

      closing = text.byteindex(/\W/, opening + 2)
      return [closing - opening + 1, nil] if closing && text.getbyte(closing) == '}'.ord

      braced_interpolation_scan(text, opening + 1)
    end

    def self.braced_expression_bytesize(fragment)
      braced_expression_scan(fragment)&.first
    end

    def self.braced_expression_scan(fragment)
      call = fragment.sub('{', 'a(')
      tokens = ::Prism.lex(call).value
      closing = closing_delimiter_from_tokens(tokens, BRACE_DEPTH_CHANGES, initial_depth: 1)
      return unless closing

      length = closing - (call.bytesize - fragment.bytesize)
      [length, trailing_comment_in_braces?(fragment, tokens, length)]
    end

    def self.braced_interpolation_scan(text, start)
      limit = text.byteindex('}', start)
      additional_braces = 1
      while limit
        scan = braced_expression_scan(text.byteslice(start..limit))
        return [scan.first + 1, scan.last] if scan
        return if limit == text.bytesize - 1

        limit = next_brace_limit(text, limit, additional_braces)
        additional_braces *= 2
      end
    end

    def self.next_brace_limit(text, limit, count)
      count.times do
        limit = text.byteindex('}', limit + 1)
        return text.bytesize - 1 unless limit
      end
      limit
    end

    # Haml accepts arguments such as { defaults, title: title }. Lex them
    # as a call, counting the original opening brace separately.
    def self.closing_delimiter_byte_offset(fragment, changes, initial_depth:)
      closing_delimiter_from_tokens(::Prism.lex(fragment).value, changes, initial_depth:)
    end

    def self.closing_delimiter_from_tokens(tokens, changes, initial_depth:)
      depth = initial_depth
      tokens.each do |token,|
        change = changes[token.type]
        next unless change

        depth += change
        return token.location.end_offset if depth.zero?
      end
      nil
    end

    def self.trailing_comment_in_braces?(fragment, tokens, length)
      content = fragment.byteslice(1, length - 2)
      return false if content.nil? || content.empty?

      comment = tokens.reverse_each.find do |token,|
        COMMENT_TOKENS.include?(token.type) && token.location.start_offset <= length
      end
      return false unless comment

      content_end = comment.first.location.end_offset - 2
      return true if content_end >= content.bytesize
      return false if content_end.negative?

      content.byteslice(content_end..).match?(/\A\s*\z/)
    end

    private_class_method :braced_interpolation_scan, :closing_delimiter_byte_offset,
                         :closing_delimiter_from_tokens, :next_brace_limit, :trailing_comment_in_braces?
  end
end
