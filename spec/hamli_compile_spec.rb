# frozen_string_literal: true

require 'hamli'
require 'open3'

RSpec.describe Hamli, '.compile' do
  def expect_successful_run(script, *features)
    output, status = Open3.capture2e(RbConfig.ruby, '-I', File.expand_path('../lib', __dir__), '-e', script, *features)
    expect(status).to be_success, output
  end

  def lazy_loading_script
    <<~'RUBY'
      before = $LOADED_FEATURES.dup
      require 'hamli'
      abort unless Hamli.parse('%p').success?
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

  it 'rejects non-string sources' do
    expect { described_class.compile(nil) }.to raise_error(ArgumentError, 'Expected template source')
  end

  it 'strips a UTF-8 BOM without changing the original binary string' do
    source = "\uFEFF%p 日本".b.freeze
    expect(described_class.compile(source)).to eq(described_class.compile('%p 日本'))
    expect(described_class.compile("\uFEFF%br")).to eq(described_class.compile('%br'))
  end

  it 'reports the first diagnostic at its normalized location' do
    expect { described_class.compile("\uFEFF%div\n  =".b) }.to raise_error(Hamli::TemplateError) do |error|
      expect(error.line).to eq(2)
      expect(error.location.start_character_column).to eq(2)
    end
  end
end
