# frozen_string_literal: true

require 'hamli'
require_relative '../support/parser_samples'

RSpec.describe Hamli::Parser do
  let(:text) { ParserSamples::JAPANESE.gsub("\n", "\r\n") }
  let(:result) { described_class.new.call(text) }
  let(:article) { result.document.children.last.children.first }

  it 'retains nested tags and class shortcuts' do
    expect(result.errors).to be_empty
    expect(result.document.children.first.body.first.location.slice).to eq('投稿一覧')
    expect(article.name).to eq('article')
    expect(article.attributes.first.location.slice).to eq('.post')
  end

  it 'retains byte offsets across CRLF lines' do
    span = article.body.first.children.first.location
    expect(span.slice).to eq('post.title')
    expect(span.start_byte_offset).to eq(text.byteindex('post.title'))
    expect(span.start_line).to eq(4)
    expect(span.start_character_column).to eq(9)
  end

  it 'counts characters for columns and bytes for offsets' do
    location = Hamli.parse("%p.abc= 名前\n").document.children.first.body.first.location
    expect(location.slice).to eq('名前')
    expect(location.end_byte_offset - location.start_byte_offset).to eq(6)
    expect(Hamli::Location.new(location.source, 11, 14).start_character_column).to eq(9)
  end

  it 'reports incomplete attributes and continues on the following line' do
    partial = Hamli.parse("%p(title=\n= name")
    expect(partial).not_to be_success
    expect(partial.errors.first.location.start_line).to eq(1)
    expect(partial.document.children.last.location.slice).to eq('name')
  end

  it 'keeps an equals sign after a space as text' do
    content = Hamli.parse('%p = foo').document.children.first.body.first
    expect(content).to be_a(Hamli::TextNode)
    expect(content.location.slice).to eq('= foo')
  end

  it 'rejects inconsistent indentation and handles empty input' do
    expect(Hamli.parse("%p\n  = x\n = y")).not_to be_success
    expect(Hamli.parse('').document.children).to be_empty
  end

  it 'keeps a partial tag and resumes at its sibling' do
    result = Hamli.parse("%article.post\n  %h2= post.title\n  %p{\n  %footer\n    = post.author")
    expect(result.errors.map { |error| error.location.slice }).to eq(['{'])
    tags = result.document.body.first.body
    expect(tags.map(&:name)).to eq(%w[h2 p footer])
    expect(tags.last.body.first.slice).to eq('post.author')
  end

  it 'points to the marker of a missing expression without consuming the next line' do
    result = Hamli.parse("%p=  \r\n= title\r\n~")
    expect(result.errors.map { |error| error.location.slice }).to eq(%w[= ~])
    expect(result.document.each_descendant(type: Hamli::ScriptNode).map(&:slice)).to eq(['title'])
  end

  it 'retains the entire silent block including blank lines and resumes at a sibling' do
    comment = "-# hidden\r\n    %p{\r\n\r\n    = ignored"
    result = Hamli.parse("%article\r\n  #{comment}\r\n  %p= title")
    expect(result.errors).to be_empty
    expect(result.document.body.first.body.map(&:slice)).to eq([comment, '%p'])
    expect(result.document.each_descendant(type: Hamli::ScriptNode).map(&:slice)).to eq(['title'])
  end

  it 'keeps inline and empty silent comments as leaves' do
    tree = Hamli.parse("-# locals: (name:)\n-#").document
    expect(tree.body.map(&:class)).to eq([Hamli::HamlCommentNode, Hamli::HamlCommentNode])
    expect(tree.body.map(&:slice)).to eq(['-# locals: (name:)', '-#'])
    expect(tree.body.first.children).to be_empty
  end

  it 'preserves doctype spelling without swallowing other output syntax' do
    result = Hamli.parse("!!! XML\n!!! 5\n!=")
    expect(result.document.body.map(&:class)).to eq([Hamli::DoctypeNode, Hamli::DoctypeNode])
    expect(result.document.body.map(&:slice)).to eq(['!!! XML', '!!! 5'])
    expect(result.errors.map { |error| error.location.slice }).to eq(['!='])
  end

  it 'distinguishes explicit self-closing tags and records the slash separately' do
    explicit, implicit = Hamli.parse("%hr.spacer/  \n%hr").document.body
    expect(explicit.slice).to eq('%hr.spacer/')
    expect(explicit.self_closing_location.slice).to eq('/')
    expect(explicit).to be_self_closing
    expect(implicit).not_to be_self_closing
  end

  it 'rejects content on self-closing tags and resumes at the next sibling' do
    result = Hamli.parse("%br/ text\n%hr/\n  %p\n%footer")
    expect(result.errors.map { |error| error.location.slice.strip }).to eq(['text', '%p'])
    expect(result.document.body.map(&:name)).to eq(%w[br hr footer])
  end

  it 'rejects children of a doctype' do
    expect(Hamli.parse("!!!\n  %p")).not_to be_success
  end

  it 'keeps the original spelling of a normalized doctype' do
    node = Hamli.parse("!!!  Strict  \r\n").document.body.first

    expect(node.type).to eq('strict')
    expect(node.type_location.slice).to eq('Strict')
    expect(node.type_location.start_character_column).to eq(5)
  end

  it 'leaves an omitted doctype unspecified' do
    node = Hamli.parse('!!!').document.body.first

    expect(node.type).to be_nil
    expect(node.type_location).to be_nil
  end

  it 'locates the original filter name after multibyte text' do
    node = Hamli.parse("日本語\r\n:CSS\n  a {}").document.body.last

    expect(node.name).to eq('css')
    expect(node.name_location.slice).to eq('CSS')
    expect(node.name_location.start_line).to eq(2)
  end

  it 'exposes script operators without changing the content span' do
    node = Hamli.parse('%p!= name').document.body.first.body.first

    expect(node.operator).to eq('!=')
    expect(node.operator_location.slice).to eq('!=')
    expect(node.slice).to eq('name')
  end

  it 'distinguishes the text operator from the interpolation content' do
    node = Hamli.parse('%p&==  Hello #{name}').document.body.first.body.first

    expect(node.operator).to eq('&==')
    expect(node.operator_location.start_character_column).to eq(2)
    expect(node.slice).to eq('Hello #{name}')
  end

  it 'leaves ordinary interpolation without an operator' do
    node = Hamli.parse('%p Hello #{name}').document.body.first.body.first

    expect(node.operator).to be_nil
    expect(node.operator_location).to be_nil
  end

  ['!', '!==', '&', '&==', '==', '\\'].each do |operator|
    it "exposes the #{operator} operator of plain text at the start of a line" do
      node = Hamli.parse("日本語\n#{operator} Hello").document.body.last

      expect(node).to be_a(Hamli::TextNode)
      expect(node.operator).to eq(operator)
      expect(node.operator_location.start_character_offset).to eq(4)
      expect(node.operator_location.end_character_column).to eq(operator.length)
    end
  end

  ['!', '!==', '&', '&==', '=='].each do |operator|
    it "exposes the #{operator} operator of plain text after a tag" do
      node = Hamli.parse("%p#{operator} Hello").document.body.first.body.first

      expect(node).to be_a(Hamli::TextNode)
      expect(node.operator).to eq(operator)
      expect(node.operator_location.start_character_column).to eq(2)
      expect(node.slice).to eq('Hello')
    end
  end

  it 'treats a backslash after a tag as text' do
    node = Hamli.parse('%p\\= Hello').document.body.first.body.first

    expect(node.operator).to be_nil
    expect(node.slice).to eq('\\= Hello')
  end

  it 'leaves plain text without an operator' do
    nodes = Hamli.parse("Hello\n%p Hello\n%p == Hello").document.each_descendant(type: Hamli::TextNode).to_a

    expect(nodes.size).to eq(3)
    expect(nodes.map(&:operator)).to all(be_nil)
    expect(nodes.map(&:operator_location)).to all(be_nil)
  end

  it 'reports only explicit whitespace controls' do
    nodes = Hamli.parse("%pre\n%p<\n%p>\n%p<>").document.body

    expect(nodes.map(&:inner_whitespace_control?)).to eq([false, true, false, true])
    expect(nodes.map(&:outer_whitespace_control?)).to eq([false, false, true, true])
  end
end
