# frozen_string_literal: true

require 'hamli'

RSpec.describe Hamli::Compiler do
  it 'restores whitespace after a failed compilation inside a captured block' do
    compiler = described_class.new
    failed = "%pre\n  = wrap do\n    :unknown\n      text"
    source = "= value\n%p next"

    expect { compiler.call(failed) }.to raise_error(Hamli::UnsupportedFeatureError)
    expect(compiler.call(source)).to eq(described_class.new.call(source))
  end
end
