# frozen_string_literal: true

require 'hamli'

RSpec.describe Hamli, '.compile' do
  it 'rejects non-string sources' do
    expect { described_class.compile(nil) }.to raise_error(ArgumentError, 'Expected template source')
  end

  it 'rejects invalid indentation' do
    expect { described_class.compile('  %a') }.to raise_error(ArgumentError, /Line 1/)
  end

  it 'raises a template error for invalid nesting' do
    expect { described_class.compile("%p= 1\n  %b hi") }.to raise_error(Hamli::TemplateError, /Line 1: cannot nest/)
  end

  it 'distinguishes an unknown filter from a syntax error' do
    source = "%div\n  :custom\n    hi"

    expect(described_class.parse(source)).to be_success
    expect { described_class.compile(source) }.to raise_error(Hamli::UnsupportedFeatureError)
    expect(Hamli::UnsupportedFeatureError.superclass).to eq(StandardError)
  end
end
