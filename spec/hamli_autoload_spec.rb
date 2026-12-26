# frozen_string_literal: true

require 'hamli'
require 'open3'

RSpec.describe Hamli do
  def expect_successful_run(script, *arguments)
    output, error, status = Open3.capture3(RbConfig.ruby, '-I', File.expand_path('../lib', __dir__), '-e', script, *arguments)
    expect(status).to be_success, error
    output
  end

  def direct_reference_script
    <<~RUBY
      require 'hamli'
      abort unless Hamli::TagNode < Hamli::ContainerNode
      abort unless Hamli.autoload?(:Compiler)
    RUBY
  end

  def parse_only_script
    <<~'RUBY'
      require 'hamli'
      abort unless Hamli.parse('%p').success?
      loaded = $LOADED_FEATURES.grep(%r{/hamli/(attribute_compiler|attribute_renderer|compiler|doctype_compiler|filter_compiler|generator|preserver|safe_html_escaper)\.rb$})
      abort loaded.inspect if loaded.any?
      abort unless Hamli.autoload?(:Compiler)
    RUBY
  end

  def compile_first_script
    <<~RUBY
      require 'hamli'
      abort unless Hamli.compile('%p').is_a?(String)
      abort unless Hamli.parse('%p').success?
    RUBY
  end

  def parse_first_script
    <<~RUBY
      require 'hamli'
      abort unless Hamli.parse('%p').success?
      abort unless Hamli.compile('%p').is_a?(String)
    RUBY
  end

  def private_constants_script
    <<~'RUBY'
      require 'hamli'
      names = %w[
        AttributeCompiler Compiler DoctypeCompiler Generator Helpers Interpolations Literal
        OriginalOffsetMap OriginalSource Parser PipeContinuations RailsHelpers
      ]
      expect_private = lambda do
        names.each do |name|
          eval("Hamli::#{name}")
          abort "#{name} should be private"
        rescue NameError => e
          abort e.message unless e.message.include?("private constant Hamli::#{name} referenced")
        end
      end
      expect_private.call
      names.each { |name| Hamli.const_get(name) }
      expect_private.call
    RUBY
  end

  def threads_script
    <<~RUBY
      require 'hamli'
      results = 8.times.map do |index|
        Thread.new do
          index.even? ? Hamli.parse('%p= value').success? : Hamli.compile('%p= value').is_a?(String)
        end
      end.map(&:value)
      abort results.inspect unless results.all?
    RUBY
  end

  it 'resolves node classes referenced directly after requiring hamli' do
    expect_successful_run(direct_reference_script)
  end

  it 'does not load compiler files when only parsing' do
    expect_successful_run(parse_only_script)
  end

  it 'supports compiling before parsing' do
    expect_successful_run(compile_first_script)
  end

  it 'supports parsing before compiling' do
    expect_successful_run(parse_first_script)
  end

  it 'keeps internal constants private' do
    expect_successful_run(private_constants_script)
  end

  it 'supports concurrent first use from multiple threads' do
    expect_successful_run(threads_script)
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

  %w[hamli/compiler hamli/engine hamli/rails hamli/tilt].each do |feature|
    [[feature], ['hamli', feature]].each do |features|
      it "supports requiring #{features.join(' then ')}" do
        expect_successful_run(require_script, *features)
      end
    end
  end

  it 'renders cached Ruby in a separate process after requiring hamli/compiler' do
    output = expect_successful_run(<<~RUBY, described_class.compile('%p= x'))
      require 'hamli/compiler'
      ['hello', %q(<&>"')].each { |x| print eval(ARGV.fetch(0)) }
    RUBY
    expect(output).to eq("<p>hello</p>\n<p>&lt;&amp;&gt;&quot;&#39;</p>\n")
  end
end
