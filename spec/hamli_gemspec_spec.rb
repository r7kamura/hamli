# frozen_string_literal: true

require 'rubygems'

RSpec.describe Hamli do
  let(:root_path) do
    File.expand_path('..', __dir__)
  end

  let(:specification) do
    Gem::Specification.load(File.join(root_path, 'hamli.gemspec'))
  end

  it 'packages only the runtime files, license, README and VERSION' do
    expected_files = Dir.chdir(root_path) do
      %w[LICENSE.txt README.md VERSION] + Dir['lib/**/*.rb']
    end

    expect(specification.files).to match_array(expected_files)
  end

  it 'depends only on prism at runtime' do
    expect(specification.runtime_dependencies.map(&:name)).to eq(%w[prism])
  end
end
