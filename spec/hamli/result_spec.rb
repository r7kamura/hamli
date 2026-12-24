# frozen_string_literal: true

require 'hamli'

RSpec.describe Hamli::Result do
  it 'protects diagnostics and the partial tree' do
    result = Hamli.parse('%p(foo=)')
    expect { result.errors.clear }.to raise_error(FrozenError)
    expect(result).not_to be_success
    expect(Ractor.shareable?(result)).to be(true)
    expect(result.value.body).to be_frozen
  end

  it 'protects nested attributes, scripts and names' do
    tag = Hamli.parse('.post(title="#{name}")= title').value.body.first
    expect { tag.attributes.clear }.to raise_error(FrozenError)
    expect { tag.attributes.first.value.clear }.to raise_error(FrozenError)
    expect { tag.attributes.last.attributes.clear }.to raise_error(FrozenError)
    expect { tag.body.clear }.to raise_error(FrozenError)
  end

  it 'keeps the entire parsed tree immutable without freezing the input' do
    source = +'%a.link#home(href=url title="Hi #{user}")= label'
    result = Hamli.parse(source)
    source.clear
    expect(result.value.slice).to start_with('%a.link')
    expect(Ractor.shareable?(result)).to be(true)
  end
end
