# frozen_string_literal: true

require 'hamli/experimental'
require_relative '../../support/parser_samples'

RSpec.describe Hamli::Experimental::Parser do
  let(:text) { ParserSamples::JAPANESE.gsub("\n", "\r\n") }
  let(:result) { described_class.new.call(text) }
  let(:article) { result.value.children.last.children.first }

  it 'retains nested tags and class shortcuts' do
    expect(result.errors).to be_empty
    expect(result.value.children.first.children.first.location.slice).to eq('投稿一覧')
    expect(article.name).to eq('article')
    expect(article.attributes.first.location.slice).to eq('.post')
  end

  it 'retains byte offsets across CRLF lines' do
    span = article.children.first.children.first.location
    expect(span.slice).to eq('post.title')
    expect(span.start_offset).to eq(text.byteindex('post.title'))
    expect(span.start_line).to eq(4)
    expect(span.start_column).to eq(9)
  end

  it 'counts characters for columns and bytes for offsets' do
    location = Hamli.parse("%p.abc= 名前\n").value.children.first.children.first.location
    expect(location.slice).to eq('名前')
    expect(location.end_offset - location.start_offset).to eq(6)
    expect(Hamli::Experimental::Location.new(location.source, 11, 14).start_column).to eq(9)
  end

  it 'reports unsupported attributes and continues on the following line' do
    partial = Hamli.parse("%p{title: title} hi\n= name")
    expect(partial).not_to be_success
    expect(partial.errors.first.location.start_line).to eq(1)
    expect(partial.value.children.last.location.slice).to eq('name')
  end

  it 'keeps an equals sign after a space as text' do
    content = Hamli.parse('%p = foo').value.children.first.children.first
    expect(content).to be_a(Hamli::Experimental::TextNode)
    expect(content.location.slice).to eq('= foo')
  end

  it 'rejects inconsistent indentation and handles empty input' do
    expect(Hamli.parse("%p\n  = x\n = y")).not_to be_success
    expect(Hamli.parse('').value.children).to be_empty
  end
end
