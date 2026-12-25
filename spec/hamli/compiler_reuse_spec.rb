# frozen_string_literal: true

require 'hamli'

RSpec.describe 'Hamli::Compiler' do
  it 'restores whitespace after a failed compilation inside a captured block' do
    compiler = Hamli.const_get(:Compiler).new
    failed = "%pre\n  = wrap do\n    :unknown\n      text"

    expect { compiler.call(failed) }.to raise_error(Hamli::UnsupportedFeatureError)
    expect(Object.new.instance_eval(compiler.call("= 1 + 1\n%p next"))).to eq("2\n<p>next</p>\n")
  end
end
