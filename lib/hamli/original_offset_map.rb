# frozen_string_literal: true

module Hamli
  class OriginalOffsetMap
    def initialize(body, encoding, bom_bytes)
      @body = body
      @encoding = encoding
      @bom_bytes = bom_bytes
    end

    def start_offset(normalized_offset)
      @bom_bytes + start_body_offset(normalized_offset)
    end

    def end_offset(normalized_offset)
      @bom_bytes + end_body_offset(normalized_offset)
    end

    private

    def start_body_offset(normalized_offset)
      matching = boundaries.select { |_, converted| converted == normalized_offset }.map(&:first)
      return matching.min unless matching.empty?

      boundaries.select { |_, converted| converted <= normalized_offset }.map(&:first).max
    end

    def end_body_offset(normalized_offset)
      boundaries.find { |_, converted| converted >= normalized_offset }&.first || @body.bytesize
    end

    def boundaries
      @boundaries ||= (0..@body.bytesize).filter_map do |offset|
        [offset, converted_bytesize(offset)]
      rescue ::Encoding::InvalidByteSequenceError, ::Encoding::UndefinedConversionError
        nil
      end
    end

    def converted_bytesize(offset)
      @body.byteslice(0, offset).force_encoding(@encoding).encode(::Encoding::UTF_8).bytesize
    end
  end
end
