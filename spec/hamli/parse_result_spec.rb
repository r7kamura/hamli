# frozen_string_literal: true

require 'hamli'

RSpec.describe Hamli::ParseResult do
  it 'returns an empty document for empty input' do
    result = Hamli.parse('')
    expect(result).to be_success
    expect(result.document.body).to be_empty
  end

  it 'retains a partial document after a syntax error' do
    result = Hamli.parse("%p\n=\n%footer")
    expect(result).not_to be_success
    expect(result.document.body.map(&:name)).to eq(%w[p footer])
  end

  it 'returns the parsed document' do
    result = Hamli.parse('%p')
    expect(result).to be_a(described_class)
    expect(result.document).to be_a(Hamli::Document)
  end

  it 'protects diagnostics and the partial tree' do
    result = Hamli.parse('%p(foo=)')
    expect { result.errors.clear }.to raise_error(FrozenError)
    expect(result).not_to be_success
    expect(result.errors.first).to be_frozen
    expect(result.document.body).to be_frozen
  end

  it 'protects nested attributes, scripts and names' do
    tag = Hamli.parse('.post(title="#{name}")= title').document.body.first
    expect { tag.attributes.clear }.to raise_error(FrozenError)
    expect { tag.attributes.first.value.clear }.to raise_error(FrozenError)
    expect { tag.attributes.last.attributes.clear }.to raise_error(FrozenError)
    expect { tag.body.clear }.to raise_error(FrozenError)
  end

  it 'protects the source text without freezing the input' do
    source = +'%a.link#home(href=url title="Hi #{user}")= label'
    result = Hamli.parse(source)
    source.clear
    expect(result.document.slice).to start_with('%a.link')
    expect(result.document.location.source.text).to be_frozen
  end
end
