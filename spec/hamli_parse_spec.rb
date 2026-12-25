# frozen_string_literal: true

require 'haml'
require 'hamli'
require_relative 'support/expression_ranges'

RSpec.describe Hamli, '.parse' do
  it 'allows Ruby percent literals and symbols after script markers' do
    tree = described_class.parse("- %i(one two).each do |item|\n  = :symbol").document
    expect(tree.each_descendant(type: Hamli::ScriptNode).map(&:slice)).to eq(['%i(one two).each do |item|', ':symbol'])
  end

  %w[!= &= ~ !~ &~].each do |marker|
    it "retains #{marker} as the output marker" do
      source = "%p#{marker}title"
      output = described_class.parse(source).document.body.first.body.first
      expect(output.operator_location.slice).to eq(marker)
      expect(output.slice).to eq('title')
    end
  end

  it 'retains whitespace control between attributes and the output marker' do
    tag = described_class.parse('%span{ title: title }><= name').document.body.first
    expect(tag.whitespace_control_location.slice).to eq('><')
    expect(tag.body.first.slice).to eq('name')
  end

  it 'does not inspect the body of a filter' do
    source = ":css\r\n  .class {\r\n    =ignored\r\n  }\r\n%p=title"
    tree = described_class.parse(source).document
    expect(tree.body.first.name).to eq('css')
    expect(tree.body.first.slice).to end_with('  }')
    expect(tree.each_descendant(type: Hamli::OutputNode).map(&:slice)).to eq(['title'])
  end

  it 'retains the original ranges of a continued comment and its interpolation' do
    source = "/ \u65e5 |\r\n  \#{name} |"
    comment, sibling = described_class.parse("%p before\r\n#{source}\r\n%p after").document.body.drop(1)
    expect(comment.slice).to eq(source)
    expect(comment.content.body.first.slice).to eq('#{name}')
    expect([comment, comment.content.body.first, sibling].map { |node| node.location.start_line }).to eq([2, 3, 4])
  end

  it 'retains the original ranges of a nested conditional comment and its interpolation' do
    source = "/[[日本 IE]] |\r\n  \#{name} |"
    comment, sibling = described_class.parse("%p before\r\n#{source}\r\n%p after").document.body.drop(1)
    expect([comment.slice, comment.condition, comment.content.body.first.slice]).to eq([source, '[[日本 IE]]', '#{name}'])
    expect([comment, comment.content.body.first, sibling].map { |node| node.location.start_line }).to eq([2, 3, 4])
    expect(comment.content.body.first.location.start_character_column).to eq(2)
  end

  it 'keeps the children of a nested conditional comment inside it' do
    comment, sibling = described_class.parse("/[[if IE]]\n  %span hello\n  world\n%p after").document.body
    expect(comment.body.map { |node| node.location.start_line }).to eq([2, 3])
    expect(comment.body.first).to be_a(Hamli::TagNode)
    expect(comment.condition).to eq('[[if IE]]')
    expect(sibling.location.start_line).to eq(4)
  end

  it 'distinguishes HTML comments from silent comments' do
    tree = described_class.parse("/[if IE]\n  %p= title\n-# hidden\n  %p= ignored").document
    expect(tree.body.map(&:class)).to eq([Hamli::HtmlCommentNode, Hamli::HamlCommentNode])
    expect(tree.each_descendant(type: Hamli::OutputNode).map(&:slice)).to eq(['title'])
  end

  it 'keeps entities, escaped text and trailing spaces out of scripts' do
    result = described_class.parse("&nbsp;\n\\- literal\n%ul  \n  %li Item")
    expect(result.errors).to be_empty
    expect(result.document.each_descendant(type: Hamli::ScriptNode).to_a).to be_empty
    expect(result.document.body.last.body.first.name).to eq('li')
  end

  it 'finds nested Ruby and skips escaped delimiters in multibyte text' do
    source = '%p 名 #{items.map { |item| item.name }} \#{ignored} #{user["}"]}'
    parts = described_class.parse(source).document.each_descendant(type: Hamli::InterpolationNode)
    expect(parts.map { |part| part.content_location.slice }).to eq(['items.map { |item| item.name }', 'user["}"]'])
  end

  it 'retains the full HTML attribute group without losing Ruby after it' do
    source = '%p(title="a) #{fn("x")}" disabled)= value'
    tag = described_class.parse(source).document.body.first
    expect(tag.attributes.first).to be_a(Hamli::HtmlAttributesNode)
    expect(tag.attributes.first.content_location.slice).to eq('title="a) #{fn("x")}" disabled')
    expect(tag.body.first.slice).to eq('value')
  end

  [['(disabled)', '{ title: title }'], ['{ title: title }', '(disabled)']].each do |groups|
    it "keeps mixed attributes in source order for #{groups.join}" do
      source = "%p.notice#{groups.join}>=title"
      result = described_class.parse(source)
      tag = result.document.body.first
      expect(tag.attributes.map(&:slice)).to eq(['.notice', *groups])
      expect(tag.whitespace_control_location.slice).to eq('>')
    end

    it "handles the script following #{groups.join}" do
      source = "%p.notice#{groups.join}>=title"
      result = described_class.parse(source)
      expect(result.errors).to be_empty
      expect(ExpressionRanges.hamli(result.document)).to eq(ExpressionRanges.haml(Haml::Parser.new({}).call(source)))
    end
  end

  it 'reports an error when the second attribute group is incomplete' do
    source = "%p(disabled){ title: title\n%h2=title"
    expect(described_class.parse(source).errors).not_to be_empty
  end

  it 'reports an error for incomplete HTML attributes' do
    source = "%p(title=\"broken)\n%h2=title"
    result = described_class.parse(source)
    expect(result.errors.size).to eq(1)
  end

  it 'matches Haml on interpolated text, including escapes' do
    source = '%p Hello #{user.name}, \#{ignored} #{count}'
    expected = ExpressionRanges.haml(Haml::Parser.new({}).call(source))
    expect(ExpressionRanges.hamli(described_class.parse(source).document)).to eq(expected)
  end
end
