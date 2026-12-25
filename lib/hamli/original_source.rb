# frozen_string_literal: true

module Hamli
  class OriginalSource < Source
    LINE_FEED = 0x0A
    CARRIAGE_RETURN = 0x0D

    private

    def build_line_starts
      return super if text.encoding.ascii_compatible?

      starts = [0]
      offset = 0
      while offset + unit_width <= text.bytesize
        starts << (offset + unit_width) if line_break_end?(offset)
        offset += unit_width
      end
      starts.freeze
    end

    def line_break_end?(offset)
      unit = code_unit(offset)
      return true if unit == LINE_FEED

      unit == CARRIAGE_RETURN && code_unit(offset + unit_width) != LINE_FEED
    end

    def code_unit(offset)
      bytes = text.byteslice(offset, unit_width)
      return unless bytes&.bytesize == unit_width

      bytes.unpack1(code_unit_format)
    end

    def code_unit_format
      if unit_width == 4
        big_endian? ? 'N' : 'V'
      else
        big_endian? ? 'n' : 'v'
      end
    end

    def unit_width
      text.encoding.name.start_with?('UTF-32') ? 4 : 2
    end

    def big_endian?
      name = text.encoding.name
      return true if name.end_with?('BE')
      return false if name.end_with?('LE')

      !text.b.start_with?(little_endian_bom)
    end

    def little_endian_bom
      unit_width == 4 ? "\xFF\xFE\x00\x00".b : "\xFF\xFE".b
    end
  end
end
