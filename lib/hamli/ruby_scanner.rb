# frozen_string_literal: true

require 'prism'

module Hamli
  class RubyScanner
    BRACE_DEPTH_CHANGES = {
      BRACE_LEFT: 1, BRACE_LEFT_ARGUMENT: 1, BRACE_LEFT_HASH: 1, BRACE_RIGHT: -1,
      EMBEXPR_BEGIN: 1, EMBEXPR_END: -1, LAMBDA_BEGIN: 1
    }.freeze
    BRACKET_DEPTH_CHANGES = { BRACKET_LEFT: 1, BRACKET_LEFT_ARRAY: 1, BRACKET_RIGHT: -1 }.freeze

    def self.valid?(source)
      ::Prism.parse_success?(source)
    end

    def self.trailing_comment?(source)
      return false unless source.include?('#') || source.include?('=begin')

      comment_end_offset = last_comment_end_offset(source)
      comment_end_offset && source.byteslice(comment_end_offset..).match?(/\A\s*\z/)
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
      return text.byteslice(opening..)[Interpolations::VARIABLE].bytesize unless text.getbyte(opening + 1) == '{'.ord

      closing = text.byteindex(/\W/, opening + 2)
      return closing - opening + 1 if closing && text.getbyte(closing) == '}'.ord

      braced_interpolation_bytesize(text, opening + 1)
    end

    def self.braced_interpolation_bytesize(text, start)
      limit = text.byteindex('}', start)
      additional_braces = 1
      while limit
        length = braced_expression_bytesize(text.byteslice(start..limit))
        return length + 1 if length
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
    def self.braced_expression_bytesize(fragment)
      call = fragment.sub('{', 'a(')
      closing = closing_delimiter_byte_offset(call, BRACE_DEPTH_CHANGES, initial_depth: 1)
      closing - (call.bytesize - fragment.bytesize) if closing
    end

    def self.closing_delimiter_byte_offset(fragment, changes, initial_depth:)
      depth = initial_depth
      ::Prism.lex(fragment).value.each do |token,|
        change = changes[token.type]
        next unless change

        depth += change
        return token.location.end_offset if depth.zero?
      end
      nil
    end

    def self.last_comment_end_offset(source)
      offset = nil
      ::Prism.lex(source).value.each do |token,|
        offset = token.location.end_offset if %i[COMMENT EMBDOC_END].include?(token.type)
      end
      offset
    end

    private_class_method :braced_interpolation_bytesize, :closing_delimiter_byte_offset, :last_comment_end_offset,
                         :next_brace_limit
  end
end
