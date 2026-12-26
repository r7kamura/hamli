# frozen_string_literal: true

require 'hamli'

RSpec.describe Hamli, '.compile' do
  def render(source)
    Object.new.instance_eval(described_class.compile(source))
  end

  it 'strips a UTF-8 BOM without changing the original binary string' do
    expect(Object.new.instance_eval(described_class.compile("\uFEFF%p 日本".b.freeze))).to eq("<p>日本</p>\n")
    expect(Object.new.instance_eval(described_class.compile("\uFEFF%br"))).to eq("<br>\n")
  end

  it 'renders static text, attributes and Ruby literals in a declared encoding' do
    source = "-# coding: Windows-31J\n".b +
             "%p(title='日本') 日本語 \#{'語'}".encode('Windows-31J').b
    expect(render(source.freeze)).to eq("<p title=\"日本\">日本語 語</p>\n")
  end

  it 'renders a source tagged with a non-UTF-8 encoding without a declaration' do
    expect(render('%p 日本語'.encode('Windows-31J'))).to eq("<p>日本語</p>\n")
    expect(render('%p 日本語'.encode('UTF-16LE'))).to eq("<p>日本語</p>\n")
  end

  it 'renders other declared encodings and the Emacs-style declaration' do
    euc = "-# coding: EUC-JP\n".b + '%p 日本'.encode('EUC-JP').b
    emacs = "-# -*- coding: Windows-31J -*-\n".b + '%p 日本'.encode('Windows-31J').b
    expect(render(euc)).to eq("<p>日本</p>\n")
    expect(render(emacs)).to eq("<p>日本</p>\n")
  end

  it 'renders a declared encoding after a UTF-8 BOM' do
    source = "\xEF\xBB\xBF-# coding: Windows-31J\n".b + '%p 日本'.encode('Windows-31J').b
    expect(render(source)).to eq("<p>日本</p>\n")
  end

  it 'does not apply an encoding declaration after the first line' do
    source = "-# hello\n-# coding: Windows-31J\n".b + '%p 日本'.encode('Windows-31J').b
    expect { described_class.compile(source) }.to raise_error(Hamli::TemplateError, /Line 3: invalid UTF-8/)
  end

  it 'reports an unknown declared encoding' do
    expect { described_class.compile("-# coding: NoSuchEncoding\n%p hi") }
      .to raise_error(Hamli::TemplateError, /Line 1: unknown encoding NoSuchEncoding/)
  end

  it 'reports an unsupported declared encoding' do
    expect { described_class.compile("-# coding: binary\n%p hi") }
      .to raise_error(Hamli::TemplateError, /Line 1: unsupported encoding ASCII-8BIT/)
    expect { described_class.compile("-# coding: UTF-7\n%p hi") }
      .to raise_error(Hamli::TemplateError, /Line 1: unsupported encoding UTF-7/)
  end

  it 'reports the line containing an invalid byte in a declared encoding' do
    source = "-# coding: Windows-31J\r\n%p ok\r\n%p a\x82 b".b
    expect { described_class.compile(source) }
      .to raise_error(Hamli::TemplateError, /Line 3: invalid Windows-31J character/) do |error|
        expect(error.location.slice.b).to eq("\x82".b)
      end
  end

  it 'reports a character that cannot be converted to UTF-8' do
    source = "-# coding: Windows-31J\n%p a\x82@b".b
    expect { described_class.compile(source) }
      .to raise_error(Hamli::TemplateError, /Line 2: Windows-31J character cannot be converted to UTF-8/)
  end

  it 'converts templates in encodings that are not ASCII compatible' do
    %w[UTF-16BE UTF-16LE UTF-32BE UTF-32LE].each do |encoding|
      expect(described_class.compile("%p あ\n".encode(encoding))).to eq(described_class.compile("%p あ\n"))
    end
  end

  it 'reports the line containing an invalid UTF-16 character' do
    source = ("%p ok\n%p x".encode('UTF-16LE').b + "\x00\xD8".b).force_encoding('UTF-16LE')
    expect { described_class.compile(source) }
      .to raise_error(Hamli::TemplateError, /Line 2: invalid UTF-16LE character/)
  end

  it 'reports the line containing an invalid UTF-8 byte' do
    expect { described_class.compile("foo\r\nbar\r\nb\xFEaz".b) }.to raise_error(ArgumentError, /Line 3: invalid UTF-8/)
  end
end
