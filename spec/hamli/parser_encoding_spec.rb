# frozen_string_literal: true

require 'hamli'

RSpec.describe 'Hamli::Parser' do
  def encode_template(encoding, template = "%p a\n")
    template.encode(encoding)
  rescue Encoding::ConverterNotFoundError
    template.b.force_encoding(encoding)
  end

  def invalid_utf16le
    ("%p \n".encode('UTF-16LE').b + "\x00\xD8".b + "\n\x00".b).force_encoding('UTF-16LE')
  end

  %w[ISO-2022-JP UTF-16 UTF-16BE UTF-16LE UTF-32 UTF-32BE UTF-32LE UTF-7].each do |encoding|
    it "returns a diagnostic for #{encoding}" do
      result = Hamli.parse(encode_template(encoding))
      expect(result).not_to be_success
      expect(result.errors.map(&:message)).to eq(["unsupported encoding #{encoding}"])
    end
  end

  it 'returns a diagnostic for an empty template in UTF-16LE' do
    result = Hamli.parse(''.encode('UTF-16LE'))
    expect(result.errors.map(&:message)).to eq(['unsupported encoding UTF-16LE'])
  end

  it 'keeps the original input and encoding' do
    source = "%p あ\n".encode('UTF-16LE')
    document = Hamli.parse(source).document
    expect([document.slice.b, document.slice.encoding]).to eq([source.b, Encoding::UTF_16LE])
    expect(document.body).to be_empty
  end

  it 'points the diagnostic at the start of the input' do
    location = Hamli.parse("%p a\n%p b\n".encode('UTF-16BE')).errors.first.location
    expect([location.start_byte_offset, location.end_byte_offset]).to eq([0, 0])
    expect([location.start_line, location.start_character_column, location.start_character_offset]).to eq([1, 0, 0])
  end

  it 'reports an invalid UTF-16 sequence as an unsupported encoding at the start' do
    location = Hamli.parse(invalid_utf16le).errors.first
    expect(location.message).to eq('unsupported encoding UTF-16LE')
    expect([location.location.start_byte_offset, location.location.end_byte_offset]).to eq([0, 0])
    expect([location.location.start_character_offset, location.location.end_character_offset]).to eq([0, 0])
  end

  it 'reads document locations of an unsupported encoding without raising' do
    location = Hamli.parse("%p a\n%p b\n".encode('UTF-32LE')).document.location
    expect([location.start_byte_offset, location.end_byte_offset]).to eq([0, 40])
    expect([location.start_character_offset, location.end_character_offset, location.start_line]).to eq([0, 40, 1])
  end

  it 'keeps reporting invalid characters in ASCII compatible encodings' do
    location = Hamli.parse("%p \xFF\n".b.force_encoding('UTF-8')).errors.first
    expect(location.message).to eq('invalid UTF-8 character')
    expect([location.location.start_byte_offset, location.location.end_byte_offset]).to eq([3, 4])
  end

  it 'keeps parsing binary input with a byte order mark' do
    binary = "\xEF\xBB\xBF%p a\n".b
    result = Hamli.parse(binary)
    expect(result).to be_success
    expect([result.document.slice.b, result.document.body.first.location.start_byte_offset]).to eq([binary, 3])
  end

  it 'keeps parsing ASCII compatible encodings other than UTF-8' do
    result = Hamli.parse("%p 猫\n".encode('Windows-31J'))
    expect(result).to be_success
    expect(result.document.slice.encoding).to eq(Encoding::Windows_31J)
  end
end
