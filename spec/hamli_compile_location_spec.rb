# frozen_string_literal: true

require 'hamli'

RSpec.describe Hamli, '.compile' do
  def syntax_error(source, filename: 'app/views/pages/show.html.hamli')
    described_class.compile(source, filename: filename)
    raise 'expected Hamli::TemplateError'
  rescue Hamli::TemplateError => e
    e
  end

  def expect_original_location(error, source, slice, line:)
    location = error.location
    expect(location.source.text.b).to eq(source.b)
    expect(location.source.text.encoding).to eq(source.encoding)
    expect(location.slice.b).to eq(slice.b)
    expect(source.b.byteslice(location.start_byte_offset...location.end_byte_offset)).to eq(slice.b)
    expect(source.byteslice(location.start_byte_offset...location.end_byte_offset).b).to eq(slice.b)
    expect(source.byteslice(location.start_byte_offset, location.byte_length).b).to eq(slice.b)
    if source.encoding.ascii_compatible?
      expect(source[location.start_character_offset...location.end_character_offset].b).to eq(slice.b)
    else
      expect(location.start_character_offset).to eq(location.start_byte_offset)
      expect(location.end_character_offset).to eq(location.end_byte_offset)
    end
    expect(location.start_line).to eq(line)
    expect(error.line).to eq(line)
    expect(error.filename).to eq('app/views/pages/show.html.hamli')
  end

  it 'maps a syntax error in a declared Windows-31J template with CRLF back to the original bytes' do
    source = "-# coding: Windows-31J\r\n".b + "%p 猫\r\n%p 犬\r\n  %span 猫\r\n".encode('Windows-31J').b
    error = syntax_error(source)

    expect(error.message).to eq('app/views/pages/show.html.hamli:4: unexpected indentation')
    expect_original_location(error, source, "%span \x94L\r\n".b, line: 4)
    expect(error.location.start_character_column).to eq(2)
  end

  it 'maps a syntax error in a declared Windows-31J template tagged as UTF-8 back to the original bytes' do
    source = ("-# coding: Windows-31J\n".b + "%p 猫\n= \n".encode('Windows-31J').b).force_encoding('UTF-8')
    error = syntax_error(source)

    expect(error.message).to eq('app/views/pages/show.html.hamli:3: expected Ruby expression')
    expect_original_location(error, source, '='.b, line: 3)
  end

  it 'maps a syntax error after a UTF-8 BOM and a Windows-31J declaration back to the original bytes' do
    source = "\xEF\xBB\xBF-# coding: Windows-31J\n".b + "%p 猫\n= \n".encode('Windows-31J').b
    error = syntax_error(source)

    expect_original_location(error, source, '='.b, line: 3)
    expect(error.location.start_byte_offset).to eq(source.b.byteindex('='))
  end

  it 'maps a syntax error in a declared ISO-2022-JP template back to the original bytes' do
    source = "-# coding: ISO-2022-JP\n".b + "%p 猫\n  犬\n".encode('ISO-2022-JP').b
    error = syntax_error(source)

    expect(error.message).to eq('app/views/pages/show.html.hamli:3: unexpected indentation')
    expect_original_location(error, source, "\e$B8$\e(B\n".b, line: 3)
  end

  it 'maps a syntax error in a UTF-16LE template without a BOM back to the original bytes' do
    source = "%p 猫\n= \n".encode('UTF-16LE')
    error = syntax_error(source)

    expect_original_location(error, source, '='.encode('UTF-16LE'), line: 2)
    expect(error.location.start_byte_offset).to eq(source.b.byteindex('='.encode('UTF-16LE').b))
  end

  it 'maps a syntax error in a UTF-16LE template with a BOM and CRLF back to the original bytes' do
    source = "\uFEFF%p 猫\r\n= \r\n".encode('UTF-16LE')
    error = syntax_error(source)

    expect_original_location(error, source, '='.encode('UTF-16LE'), line: 2)
  end

  it 'maps a syntax error in a UTF-16BE template back to the original bytes' do
    source = "%p 猫\r\n= \r\n".encode('UTF-16BE')
    error = syntax_error(source)

    expect_original_location(error, source, '='.encode('UTF-16BE'), line: 2)
  end

  it 'keeps byte offsets and restores character offsets for an ASCII-8BIT UTF-8 template' do
    source = "%p 猫\n= \n".b
    error = syntax_error(source)

    expect_original_location(error, source, '='.b, line: 2)
    expect(error.location.start_character_offset).to eq(7)
    expect(described_class.parse(source).errors.first.location.start_character_offset).to eq(error.location.start_character_offset)
  end

  it 'keeps the original location of a UTF-8 syntax error' do
    source = "%p 猫\n= \n"
    error = syntax_error(source)

    expect_original_location(error, source, '=', line: 2)
    expect(error.location.start_character_offset).to eq(5)
  end

  it 'does not build an offset map while compiling a valid template' do
    source = "-# coding: Windows-31J\n".b + '%p 猫'.encode('Windows-31J').b
    allow(described_class.const_get(:OriginalOffsetMap)).to receive(:new).and_call_original

    expect(Object.new.instance_eval(described_class.compile(source))).to eq("<p>猫</p>\n")
    expect(described_class.const_get(:OriginalOffsetMap)).not_to have_received(:new)
  end

  it 'builds an offset map only after a syntax error in a converted template' do
    source = "-# coding: Windows-31J\n".b + "%p 猫\n= \n".encode('Windows-31J').b
    allow(described_class.const_get(:OriginalOffsetMap)).to receive(:new).and_call_original

    expect { described_class.compile(source) }.to raise_error(Hamli::TemplateError)
    expect(described_class.const_get(:OriginalOffsetMap)).to have_received(:new).once
  end
end
