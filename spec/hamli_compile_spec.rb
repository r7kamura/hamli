# frozen_string_literal: true

require 'hamli'
require 'open3'

RSpec.describe Hamli, '.compile' do
  def expect_successful_run(script, *arguments)
    output, error, status = Open3.capture3(RbConfig.ruby, '-I', File.expand_path('../lib', __dir__), '-e', script, *arguments)
    expect(status).to be_success, error
    output
  end

  def lazy_loading_script
    <<~'RUBY'
      before = $LOADED_FEATURES.dup
      require 'hamli'
      abort unless Hamli.parse('%p= x').success?
      abort unless Hamli::TemplateError < ArgumentError
      abort unless Hamli::UnsupportedFeatureError < StandardError
      abort unless Hamli.autoload?(:Compiler)
      abort if ($LOADED_FEATURES - before).grep(%r{/(erb|erb/escape|hamli/generator|tilt|action_view)\.rb$}).any?
      abort unless Hamli.compile('%input(disabled)', format: :xhtml).include?('disabled=')
    RUBY
  end

  def require_script
    <<~RUBY
      ARGV.each { |feature| require feature }
      abort if defined?(Hamli::Engine)
      abort unless Hamli.parse('%p').success?
      abort unless Hamli.compile('%p').is_a?(String)
    RUBY
  end

  it 'loads the compiler and ERB only when compiling' do
    expect_successful_run(lazy_loading_script)
  end

  it 'renders cached Ruby in a separate process after requiring hamli/compiler' do
    output = expect_successful_run(<<~RUBY, described_class.compile('%p= x'))
      require 'hamli/compiler'
      ['hello', %q(<&>"')].each { |x| print eval(ARGV.fetch(0)) }
    RUBY
    expect(output).to eq("<p>hello</p>\n<p>&lt;&amp;&gt;&quot;&#39;</p>\n")
  end

  %w[hamli/compiler hamli/engine hamli/rails hamli/tilt].each do |feature|
    [[feature], ['hamli', feature]].each do |features|
      it "supports requiring #{features.join(' then ')}" do
        expect_successful_run(require_script, *features)
      end
    end
  end

  it 'rejects non-string sources' do
    expect { described_class.compile(nil) }.to raise_error(ArgumentError, 'Expected template source')
  end

  it 'strips a UTF-8 BOM without changing the original binary string' do
    expect(Object.new.instance_eval(described_class.compile("\uFEFF%p 日本".b.freeze))).to eq("<p>日本</p>\n")
    expect(Object.new.instance_eval(described_class.compile("\uFEFF%br"))).to eq("<br>\n")
  end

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

  it 'includes the filename and line in an encoding error' do
    expect { described_class.compile("-# coding: NoSuchEncoding\n%p hi", filename: 'app/views/pages/show.html.hamli') }
      .to raise_error(Hamli::TemplateError, 'app/views/pages/show.html.hamli:1: unknown encoding NoSuchEncoding')
  end

  it 'reports the first diagnostic at its normalized location' do
    expect { described_class.compile("\uFEFF%div\n  =".b) }.to raise_error(Hamli::TemplateError) do |error|
      expect(error.line).to eq(2)
      expect(error.location.start_character_column).to eq(2)
    end
  end

  def render(source)
    Object.new.instance_eval(described_class.compile(source))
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
        expect(error.location.slice).to eq("\x82".b.dup.force_encoding('Windows-31J'))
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
end
