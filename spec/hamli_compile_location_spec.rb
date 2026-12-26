# frozen_string_literal: true

require 'hamli'

RSpec.describe Hamli, '.compile' do
  def compilation_error(source, filename: 'app/views/pages/show.html.hamli')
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

  describe 'syntax errors' do
    it 'includes the filename and line in a syntax error' do
      expect { described_class.compile("%div\n  %p\n %b", filename: 'app/views/pages/show.html.hamli') }
        .to raise_error(Hamli::TemplateError, 'app/views/pages/show.html.hamli:3: unexpected indentation') do |error|
          expect(error).to have_attributes(filename: 'app/views/pages/show.html.hamli', line: 3, location: have_attributes(start_line: 3))
        end
    end

    it 'keeps the previous syntax error message without a filename' do
      expect { described_class.compile('  %a') }.to raise_error(Hamli::TemplateError, 'Line 1: unexpected indentation') do |error|
        expect(error).to have_attributes(filename: nil, line: 1)
      end
      expect { described_class.compile('  %a', filename: '') }.to raise_error(Hamli::TemplateError, 'Line 1: unexpected indentation')
    end

    it 'reports the first diagnostic at its normalized location' do
      expect { described_class.compile("\uFEFF%div\n  =".b) }.to raise_error(Hamli::TemplateError) do |error|
        expect(error.line).to eq(2)
        expect(error.location.start_character_column).to eq(2)
      end
    end

    it 'reports the offending attribute on the continuation line' do
      source = "%p(foo='bar'\r\n日本 'bad')"
      expect { described_class.compile(source) }.to raise_error(Hamli::TemplateError) do |error|
        expect(error.line).to eq(2)
        expect(error.message).to include('invalid attribute list')
      end
    end

    it 'maps a syntax error in a declared Windows-31J template with CRLF back to the original bytes' do
      source = "-# coding: Windows-31J\r\n".b + "%p 猫\r\n%p 犬\r\n  %span 猫\r\n".encode('Windows-31J').b
      error = compilation_error(source)

      expect(error.message).to eq('app/views/pages/show.html.hamli:4: unexpected indentation')
      expect_original_location(error, source, "%span \x94L\r\n".b, line: 4)
      expect(error.location.start_character_column).to eq(2)
    end

    it 'maps a syntax error in a declared Windows-31J template tagged as UTF-8 back to the original bytes' do
      source = ("-# coding: Windows-31J\n".b + "%p 猫\n= \n".encode('Windows-31J').b).force_encoding('UTF-8')
      error = compilation_error(source)

      expect(error.message).to eq('app/views/pages/show.html.hamli:3: expected Ruby expression')
      expect_original_location(error, source, '='.b, line: 3)
    end

    it 'maps a syntax error after a UTF-8 BOM and a Windows-31J declaration back to the original bytes' do
      source = "\xEF\xBB\xBF-# coding: Windows-31J\n".b + "%p 猫\n= \n".encode('Windows-31J').b
      error = compilation_error(source)

      expect_original_location(error, source, '='.b, line: 3)
      expect(error.location.start_byte_offset).to eq(source.b.byteindex('='))
    end

    it 'maps a syntax error in a declared ISO-2022-JP template back to the original bytes' do
      source = "-# coding: ISO-2022-JP\n".b + "%p 猫\n  犬\n".encode('ISO-2022-JP').b
      error = compilation_error(source)

      expect(error.message).to eq('app/views/pages/show.html.hamli:3: unexpected indentation')
      expect_original_location(error, source, "\e$B8$\e(B\n".b, line: 3)
    end

    it 'maps a syntax error in a UTF-16LE template without a BOM back to the original bytes' do
      source = "%p 猫\n= \n".encode('UTF-16LE')
      error = compilation_error(source)

      expect_original_location(error, source, '='.encode('UTF-16LE'), line: 2)
      expect(error.location.start_byte_offset).to eq(source.b.byteindex('='.encode('UTF-16LE').b))
    end

    it 'maps a syntax error in a UTF-16LE template with a BOM and CRLF back to the original bytes' do
      source = "\uFEFF%p 猫\r\n= \r\n".encode('UTF-16LE')
      error = compilation_error(source)

      expect_original_location(error, source, '='.encode('UTF-16LE'), line: 2)
    end

    it 'maps a syntax error in a UTF-16BE template back to the original bytes' do
      source = "%p 猫\r\n= \r\n".encode('UTF-16BE')
      error = compilation_error(source)

      expect_original_location(error, source, '='.encode('UTF-16BE'), line: 2)
    end

    it 'keeps byte offsets and restores character offsets for an ASCII-8BIT UTF-8 template' do
      source = "%p 猫\n= \n".b
      error = compilation_error(source)

      expect_original_location(error, source, '='.b, line: 2)
      expect(error.location.start_character_offset).to eq(7)
      expect(described_class.parse(source).errors.first.location.start_character_offset).to eq(error.location.start_character_offset)
    end

    it 'keeps the original location of a UTF-8 syntax error' do
      source = "%p 猫\n= \n"
      error = compilation_error(source)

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

  describe 'encoding errors' do
    it 'includes the filename and line in an encoding error' do
      expect { described_class.compile("-# coding: NoSuchEncoding\n%p hi", filename: 'app/views/pages/show.html.hamli') }
        .to raise_error(Hamli::TemplateError, 'app/views/pages/show.html.hamli:1: unknown encoding NoSuchEncoding')
    end

    it 'reports an invalid byte in a declared Windows-31J template on the original input' do
      source = "-# coding: Windows-31J\r\n%p ok\r\n%p a\x82 b".b
      error = compilation_error(source)

      expect(error.message).to eq('app/views/pages/show.html.hamli:3: invalid Windows-31J character')
      expect_original_location(error, source, "\x82".b, line: 3)
      expect(error.location.start_byte_column).to eq(4)
    end

    it 'reports an undefined Windows-31J conversion on the original input' do
      source = "-# coding: Windows-31J\n".b + "%p 猫\n".encode('Windows-31J').b + "%p \x82@b\n".b
      error = compilation_error(source)

      expect(error.message).to eq('app/views/pages/show.html.hamli:3: Windows-31J character cannot be converted to UTF-8')
      expect_original_location(error, source, "\x82@".b, line: 3)
    end

    it 'keeps the UTF-8 BOM in the location of an invalid byte in a declared Windows-31J template' do
      source = "\xEF\xBB\xBF-# coding: Windows-31J\r\n".b + "%p 猫\r\n".encode('Windows-31J').b + "%p a\x82 b\r\n".b
      error = compilation_error(source)

      expect_original_location(error, source, "\x82".b, line: 3)
      expect(error.location.start_byte_offset).to eq(source.b.byteindex("\x82".b))
    end

    it 'keeps the UTF-8 BOM in the location of an unknown encoding declaration' do
      source = "\xEF\xBB\xBF-# coding: NoSuchEncoding\n%p hi\n".b
      error = compilation_error(source)

      expect(error.message).to eq('app/views/pages/show.html.hamli:1: unknown encoding NoSuchEncoding')
      expect_original_location(error, source, 'NoSuchEncoding', line: 1)
      expect(error.location.start_byte_offset).to eq(14)
    end

    it 'keeps the UTF-8 BOM in the location of an unsupported Emacs-style encoding declaration' do
      source = "\xEF\xBB\xBF-# -*- coding: UTF-7 -*-\r\n%p hi\r\n".b
      error = compilation_error(source)

      expect(error.message).to eq('app/views/pages/show.html.hamli:1: unsupported encoding UTF-7')
      expect_original_location(error, source, 'UTF-7', line: 1)
    end

    it 'reports an unknown encoding declaration without a BOM on the original input' do
      source = "-# coding: NoSuchEncoding\r\n%p hi\r\n".b
      error = compilation_error(source)

      expect_original_location(error, source, 'NoSuchEncoding', line: 1)
    end

    it 'reports an invalid ISO-2022-JP sequence on the original input' do
      source = "-# coding: ISO-2022-JP\n".b + "%p 猫\n".encode('ISO-2022-JP').b + "%p \e$B!\n".b
      error = compilation_error(source)

      expect(error.message).to eq('app/views/pages/show.html.hamli:3: invalid ISO-2022-JP character')
      expect_original_location(error, source, "\e".b, line: 3)
    end

    it 'reports an invalid UTF-16LE surrogate on the original input' do
      source = ("%p ok\n%p x".encode('UTF-16LE').b + "\x00\xD8".b).force_encoding('UTF-16LE')
      error = compilation_error(source)

      expect(error.message).to eq('app/views/pages/show.html.hamli:2: invalid UTF-16LE character')
      expect_original_location(error, source, "\x00\xD8".b, line: 2)
    end

    it 'reports an invalid UTF-16LE surrogate after a BOM and CRLF lines on the original input' do
      source = ("\uFEFF%p 猫\r\n%p ok\r\n%p x".encode('UTF-16LE').b + "\x00\xD8".b + "\r\x00\n\x00".b).force_encoding('UTF-16LE')
      error = compilation_error(source)

      expect_original_location(error, source, "\x00\xD8".b, line: 3)
      expect(error.location.start_byte_offset).to eq(source.b.byteindex("\x00\xD8".b))
    end

    it 'reports an incomplete UTF-16LE byte at the end on the original input' do
      source = ("%p ok\r\n%p x\r\n".encode('UTF-16LE').b + "\x41".b).force_encoding('UTF-16LE')
      error = compilation_error(source)

      expect_original_location(error, source, 'A', line: 3)
    end

    it 'reports an invalid UTF-16BE surrogate after a BOM on the original input' do
      source = ("\uFEFF%p 猫\n%p x".encode('UTF-16BE').b + "\xD8\x00".b).force_encoding('UTF-16BE')
      error = compilation_error(source)

      expect_original_location(error, source, "\xD8\x00".b, line: 2)
    end

    it 'reports an invalid surrogate in a UTF-16 template with a little endian BOM on the original input' do
      source = ("\uFEFF%p 猫\n%p ok\n%p x".encode('UTF-16LE').b + "\x00\xD8".b).force_encoding('UTF-16')
      error = compilation_error(source)

      expect(error.message).to eq('app/views/pages/show.html.hamli:3: invalid UTF-16 character')
      expect_original_location(error, source, "\x00\xD8".b, line: 3)
    end

    it 'reports an invalid surrogate in a UTF-16 template with a big endian BOM on the original input' do
      source = ("\uFEFF%p 猫\n%p x".encode('UTF-16BE').b + "\xD8\x00".b).force_encoding('UTF-16')
      error = compilation_error(source)

      expect_original_location(error, source, "\xD8\x00".b, line: 2)
    end

    it 'reports a UTF-16 template without a BOM at the start of the original input' do
      source = "%p a\n".encode('UTF-16BE').force_encoding('UTF-16')
      error = compilation_error(source)

      expect(error.message).to eq('app/views/pages/show.html.hamli:1: invalid UTF-16 character')
      expect_original_location(error, source, "\x00%".b, line: 1)
    end

    it 'reports an invalid UTF-32LE character after a BOM on the original input' do
      source = ("\uFEFF%p 猫\r\n%p x".encode('UTF-32LE').b + "\x00\x00\x11\x00".b).force_encoding('UTF-32LE')
      error = compilation_error(source)

      expect_original_location(error, source, "\x00\x00\x11\x00".b, line: 2)
    end

    it 'reports an invalid character in a UTF-32 template with a little endian BOM on the original input' do
      source = ("\uFEFF%p 猫\n%p x".encode('UTF-32LE').b + "\x00\x00\x11\x00".b).force_encoding('UTF-32')
      error = compilation_error(source)

      expect_original_location(error, source, "\x00\x00\x11\x00".b, line: 2)
    end

    it 'does not build an offset map when encoding conversion fails' do
      source = ("%p ok\n%p x".encode('UTF-16LE').b + "\x00\xD8".b).force_encoding('UTF-16LE')
      allow(described_class.const_get(:OriginalOffsetMap)).to receive(:new).and_call_original

      expect { described_class.compile(source) }.to raise_error(Hamli::TemplateError)
      expect(described_class.const_get(:OriginalOffsetMap)).not_to have_received(:new)
    end

    it 'does not build an offset map while compiling a valid UTF-16 template' do
      allow(described_class.const_get(:OriginalOffsetMap)).to receive(:new).and_call_original

      expect(described_class.compile("\uFEFF%p 猫\n".encode('UTF-16BE'))).to eq(described_class.compile("%p 猫\n"))
      expect(described_class.const_get(:OriginalOffsetMap)).not_to have_received(:new)
    end
  end

  describe 'unsupported features' do
    it 'locates the unknown filter' do
      source = "%div\n  :custom\n    hi"

      expect { described_class.compile(source) }.to raise_error(Hamli::UnsupportedFeatureError, 'Line 2: unsupported filter custom') do |error|
        expect(error.line).to eq(2)
        expect(error.location.start_character_column).to eq(2)
      end
    end

    it 'includes the filename in an unsupported filter error' do
      expect { described_class.compile("%div\n  :custom\n    hi", filename: 'app/views/pages/show.html.hamli') }
        .to raise_error(Hamli::UnsupportedFeatureError, 'app/views/pages/show.html.hamli:2: unsupported filter custom') do |error|
          expect(error).to have_attributes(filename: 'app/views/pages/show.html.hamli', line: 2, location: have_attributes(start_character_column: 2))
        end
    end
  end
end
