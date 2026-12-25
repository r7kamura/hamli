# frozen_string_literal: true

module Hamli
  class CompilerSource
    UTF_8_BYTE_ORDER_MARK = "\xEF\xBB\xBF".b

    attr_reader :normalized

    def initialize(source, filename)
      @source = source
      @filename = filename
      @normalized = normalize
    end

    def syntax_error(diagnostic)
      TemplateError.new(original_diagnostic(diagnostic), filename: @filename)
    end

    private

    def normalize
      bytes = @source.b
      @byte_order_mark_length = utf_8_byte_order_mark?(bytes) ? UTF_8_BYTE_ORDER_MARK.bytesize : 0
      bytes = bytes.byteslice(3..) if @byte_order_mark_length.positive?
      @body = bytes
      @declared_encoding = parse_declared_encoding if @source.encoding.ascii_compatible?
      @encoding = source_encoding
      return @source.b.force_encoding(@encoding) if @encoding == ::Encoding::UTF_8

      transcode_source(bytes.dup.force_encoding(@encoding))
    end

    def utf_8_byte_order_mark?(bytes)
      @source.encoding.ascii_compatible? && bytes.start_with?(UTF_8_BYTE_ORDER_MARK)
    end

    def parse_declared_encoding
      first_line = @body.split("\n", 2).first.to_s
      prefix = first_line.match(/\A-\s*#\s*/n)
      return unless prefix

      rest = first_line.byteslice(prefix.end(0)..)
      emacs = rest.match(/.*?-\*-\s*([^\s'":;]+)\s*:\s*("(?:\\.|[^"])*"|[^\s;]+?)[\s;]*-\*-/n)
      if emacs && emacs[1].match?(/\A(?:en)?coding\z/in)
        name = emacs[2].delete_prefix('"').delete_suffix('"')
        return [name, prefix.end(0) + emacs.begin(2), emacs[2].bytesize]
      end

      coding = rest.match(/.*?coding[=:]\s*([\w-]+)/in)
      [coding[1], prefix.end(0) + coding.begin(1), coding[1].bytesize] if coding
    end

    def source_encoding
      return ::Encoding.find(@declared_encoding.first) if @declared_encoding
      return ::Encoding::UTF_8 if @byte_order_mark_length.positive? || @source.encoding == ::Encoding::BINARY

      @source.encoding
    rescue ::ArgumentError
      raise_encoding_error(@declared_encoding[1], @declared_encoding[2], "unknown encoding #{@declared_encoding.first}")
    end

    def transcode_source(text)
      raise_encoding_error(@declared_encoding[1], @declared_encoding[2], "unsupported encoding #{@encoding.name}") if @encoding == ::Encoding::BINARY

      text.encode(::Encoding::UTF_8)
    rescue ::Encoding::ConverterNotFoundError
      offset, length = @declared_encoding ? @declared_encoding[1, 2] : [0, 0]
      raise_encoding_error(offset, length, "unsupported encoding #{@encoding.name}")
    rescue ::Encoding::InvalidByteSequenceError, ::Encoding::UndefinedConversionError => e
      raise_conversion_error(text, e)
    end

    def raise_conversion_error(text, error)
      message = if error.is_a?(::Encoding::UndefinedConversionError)
                  "#{@encoding.name} character cannot be converted to UTF-8"
                else
                  "invalid #{@encoding.name} character"
                end
      scanned = scanned_conversion_text(text)
      return raise_encoding_error(0, missing_byte_order_mark_length(text), message) unless scanned

      _line, line_start, line_text = conversion_error_line(scanned)
      character_offset, character_length = conversion_error_character(line_text)
      raise_encoding_error(line_start + character_offset, character_length, message)
    end

    def scanned_conversion_text(text)
      name = text.encoding.name
      return text unless %w[UTF-16 UTF-32].include?(name)

      endian_encoding = byte_order_mark_encoding(text.b, name)
      text.b.force_encoding(endian_encoding) if endian_encoding
    end

    def byte_order_mark_encoding(bytes, name)
      if name == 'UTF-16'
        return 'UTF-16LE' if bytes.start_with?("\xFF\xFE".b)
        return 'UTF-16BE' if bytes.start_with?("\xFE\xFF".b)
      else
        return 'UTF-32LE' if bytes.start_with?("\xFF\xFE\x00\x00".b)
        return 'UTF-32BE' if bytes.start_with?("\x00\x00\xFE\xFF".b)
      end
      nil
    end

    def missing_byte_order_mark_length(text)
      [text.encoding.name == 'UTF-32' ? 4 : 2, text.bytesize].min
    end

    def conversion_error_line(text)
      segments = line_segments(text)
      offset = 0
      segments.each_with_index do |segment, index|
        begin
          segment.encode(::Encoding::UTF_8)
        rescue ::Encoding::InvalidByteSequenceError, ::Encoding::UndefinedConversionError
          return [index + 1, offset, segment] unless prefix_converts?(text, offset + segment.bytesize)
        end
        offset += segment.bytesize
      end
      offset = 0
      segments.each_with_index do |segment, index|
        offset += segment.bytesize
        return [index + 1, offset - segment.bytesize, segment] unless prefix_converts?(text, offset)
      end
      [1, 0, segments.first.to_s]
    end

    def prefix_converts?(text, length)
      text.byteslice(0, length).encode(::Encoding::UTF_8)
      true
    rescue ::Encoding::InvalidByteSequenceError, ::Encoding::UndefinedConversionError
      false
    end

    def line_segments(text)
      segments = []
      start = 0
      offset = 0
      characters = text.each_char.to_a
      characters.each_with_index do |character, index|
        offset += character.bytesize
        next unless line_break?(character, characters[index + 1])

        segments << text.byteslice(start...offset)
        start = offset
      end
      segments << text.byteslice(start..) if start < text.bytesize || segments.empty?
      segments
    end

    def line_break?(character, following)
      converted = character.encode(::Encoding::UTF_8)
      converted == "\n" || (converted == "\r" && following&.encode(::Encoding::UTF_8) != "\n")
    rescue ::Encoding::InvalidByteSequenceError, ::Encoding::UndefinedConversionError
      false
    end

    def conversion_error_character(line_text)
      offset = 0
      line_text.each_char do |character|
        return [offset, character.bytesize] unless character.valid_encoding? && converts?(character)

        offset += character.bytesize
      end
      [0, line_text.byteslice(0, 1).to_s.bytesize]
    end

    def converts?(character)
      character.encode(::Encoding::UTF_8)
      true
    rescue ::Encoding::InvalidByteSequenceError, ::Encoding::UndefinedConversionError
      false
    end

    def raise_encoding_error(offset, length, message)
      start_byte_offset = offset + @byte_order_mark_length
      location = Location.new(encoding_error_source, start_byte_offset, start_byte_offset + length)
      raise TemplateError.new(Diagnostic.new(location, message), filename: @filename)
    end

    def encoding_error_source
      name = @source.encoding.name
      name.start_with?('UTF-16', 'UTF-32') ? OriginalSource.new(@source) : Source.new(@source)
    end

    def original_diagnostic(diagnostic)
      location = diagnostic.location
      return diagnostic if original_source?(location)

      Diagnostic.new(
        Location.new(original_source, *original_byte_range(location)),
        diagnostic.message
      )
    end

    def original_source?(location)
      location.source.text.b == @source.b && location.source.text.encoding == @source.encoding
    end

    def original_source
      @source.encoding.ascii_compatible? ? Source.new(@source) : OriginalSource.new(@source)
    end

    def original_byte_range(location)
      return [location.start_byte_offset, location.end_byte_offset] if normalized.b == @source.b

      mapper = OriginalOffsetMap.new(@body, @encoding, @byte_order_mark_length)
      [mapper.start_offset(location.start_byte_offset), mapper.end_offset(location.end_byte_offset)]
    end
  end
end
