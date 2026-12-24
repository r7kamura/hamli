# frozen_string_literal: true

require 'hamli'
require_relative '../support/parser_samples'

RSpec.describe Hamli::Parser do
  let(:text) { ParserSamples::JAPANESE.gsub("\n", "\r\n") }
  let(:result) { described_class.new.call(text) }
  let(:article) { result.value.children.last.children.first }

  it 'retains nested tags and class shortcuts' do
    expect(result.errors).to be_empty
    expect(result.value.children.first.body.first.location.slice).to eq('投稿一覧')
    expect(article.name).to eq('article')
    expect(article.attributes.first.location.slice).to eq('.post')
  end

  it 'retains byte offsets across CRLF lines' do
    span = article.body.first.children.first.location
    expect(span.slice).to eq('post.title')
    expect(span.start_offset).to eq(text.byteindex('post.title'))
    expect(span.start_line).to eq(4)
    expect(span.start_column).to eq(9)
  end

  it 'counts characters for columns and bytes for offsets' do
    location = Hamli.parse("%p.abc= 名前\n").value.children.first.body.first.location
    expect(location.slice).to eq('名前')
    expect(location.end_offset - location.start_offset).to eq(6)
    expect(Hamli::Location.new(location.source, 11, 14).start_column).to eq(9)
  end

  it 'reports unsupported attributes and continues on the following line' do
    partial = Hamli.parse("%p{title: title} hi\n= name")
    expect(partial).not_to be_success
    expect(partial.errors.first.location.start_line).to eq(1)
    expect(partial.value.children.last.location.slice).to eq('name')
  end

  it 'keeps an equals sign after a space as text' do
    content = Hamli.parse('%p = foo').value.children.first.body.first
    expect(content).to be_a(Hamli::TextNode)
    expect(content.location.slice).to eq('= foo')
  end

  it 'rejects inconsistent indentation and handles empty input' do
    expect(Hamli.parse("%p\n  = x\n = y")).not_to be_success
    expect(Hamli.parse('').value.children).to be_empty
  end

  it 'keeps a partial tag and resumes at its sibling' do
    result = Hamli.parse("%article.post\n  %h2= post.title\n  %p{\n  %footer\n    = post.author")
    expect(result.errors.map { |error| error.location.slice }).to eq(['{'])
    tags = result.value.body.first.body
    expect(tags.map(&:name)).to eq(%w[h2 p footer])
    expect(tags.last.body.first.slice).to eq('post.author')
  end

  it 'points to the marker of a missing expression without consuming the next line' do
    result = Hamli.parse("%p=  \r\n= title\r\n-")
    expect(result.errors.map { |error| error.location.slice }).to eq(%w[= -])
    expect(result.value.each_descendant(type: Hamli::ScriptNode).map(&:slice)).to eq(['title'])
  end

  it 'retains the entire silent block including blank lines and resumes at a sibling' do
    comment = "-# hidden\r\n    %p{\r\n\r\n    = ignored"
    result = Hamli.parse("%article\r\n  #{comment}\r\n  %p= title")
    expect(result.errors).to be_empty
    expect(result.value.body.first.body.map(&:slice)).to eq([comment, '%p'])
    expect(result.value.each_descendant(type: Hamli::ScriptNode).map(&:slice)).to eq(['title'])
  end

  it 'keeps inline and empty silent comments as leaves' do
    tree = Hamli.parse("-# locals: (name:)\n-#").value
    expect(tree.body.map(&:class)).to eq([Hamli::HamlCommentNode, Hamli::HamlCommentNode])
    expect(tree.body.map(&:slice)).to eq(['-# locals: (name:)', '-#'])
    expect(tree.body.first.children).to be_empty
  end

  it 'preserves doctype spelling without swallowing other output syntax' do
    result = Hamli.parse("!!! XML\n!!! 5\n!= html")
    expect(result.value.body.map(&:class)).to eq([Hamli::DoctypeNode, Hamli::DoctypeNode])
    expect(result.value.body.map(&:slice)).to eq(['!!! XML', '!!! 5'])
    expect(result.errors.map { |error| error.location.slice }).to eq(['!= html'])
  end

  it 'distinguishes explicit self-closing tags and records the slash separately' do
    explicit, implicit = Hamli.parse("%hr.spacer/  \n%hr").value.body
    expect(explicit.slice).to eq('%hr.spacer/')
    expect(explicit.self_closing_location.slice).to eq('/')
    expect(explicit).to be_self_closing
    expect(implicit).not_to be_self_closing
  end

  it 'rejects content on self-closing tags and resumes at the next sibling' do
    result = Hamli.parse("%br/ text\n%hr/\n  %p\n%footer")
    expect(result.errors.map { |error| error.location.slice.strip }).to eq(['text', '%p'])
    expect(result.value.body.map(&:name)).to eq(%w[br hr footer])
  end

  it 'rejects children of a doctype' do
    expect(Hamli.parse("!!!\n  %p")).not_to be_success
  end
end
