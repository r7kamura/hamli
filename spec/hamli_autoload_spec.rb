# frozen_string_literal: true

require 'hamli'
require 'open3'

RSpec.describe Hamli do
  def expect_successful_run(script, *arguments)
    output, error, status = Open3.capture3(RbConfig.ruby, '-I', File.expand_path('../lib', __dir__), '-e', script, *arguments)
    expect(status).to be_success, error
    output
  end

  it 'parses without loading the compiler or ERB' do
    expect_successful_run(<<~'RUBY')
      before = $LOADED_FEATURES.dup
      require 'hamli'
      abort 'parse failed' unless Hamli.parse('%p= value').success?
      loaded = ($LOADED_FEATURES - before).grep(%r{/(hamli/compiler|hamli/generator|erb|erb/escape)\.rb$})
      abort loaded.inspect unless loaded.empty?
    RUBY
  end

  it 'registers the .haml extension when loading the Tilt integration' do
    expect_successful_run(<<~RUBY)
      require 'hamli/tilt'
      abort 'unexpected template handler' unless Tilt['haml'] == Hamli::Template
    RUBY
  end

  it 'supports concurrent first use from multiple threads' do
    expect_successful_run(<<~RUBY)
      require 'hamli'
      results = 8.times.map do |index|
        Thread.new do
          index.even? ? Hamli.parse('%p= value').success? : Hamli.compile('%p= value').is_a?(String)
        end
      end.map(&:value)
      abort results.inspect unless results.all?
    RUBY
  end

  it 'renders cached Ruby in a separate process after requiring hamli/compiler' do
    output = expect_successful_run(<<~RUBY, described_class.compile('%p= x'))
      require 'hamli/compiler'
      ['hello', %q(<&>"')].each { |x| print eval(ARGV.fetch(0)) }
    RUBY
    expect(output).to eq("<p>hello</p>\n<p>&lt;&amp;&gt;&quot;&#39;</p>\n")
  end
end
