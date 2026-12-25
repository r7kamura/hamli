# frozen_string_literal: true

require 'hamli/engine'

RSpec.describe Hamli::Compiler do
  it 'restores whitespace after a failed compilation inside a captured block' do
    compiler = described_class.new
    failed = Hamli.parse("%pre\n  = wrap do\n    :unknown\n      text").document
    document = Hamli.parse("= value\n%p next").document

    expect { compiler.call(failed) }.to raise_error(Hamli::UnsupportedFeatureError)
    expect(compiler.call(document)).to eq(described_class.new.call(document))
  end
end
