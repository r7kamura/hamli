# frozen_string_literal: true

require 'haml'
require 'hamli/linter'
require_relative 'support/expression_ranges'

RSpec.describe Hamli, '.parse' do
  it 'allows Ruby percent literals and symbols after script markers' do
    tree = described_class.parse("- %i(one two).each do |item|\n  = :symbol").value
    expect(tree.each_descendant(type: Hamli::ScriptNode).map(&:slice)).to eq(['%i(one two).each do |item|', ':symbol'])
  end

  %w[!= &= ~ !~ &~].each do |marker|
    it "retains #{marker} when fixing marker spacing" do
      source = "%p#{marker}title"
      output = described_class.parse(source).value.body.first.body.first
      expect(output.operator_location.slice).to eq(marker)
      expect(output.slice).to eq('title')
      expect(Hamli::Linter.new.call(source).corrected).to eq("%p#{marker} title")
    end
  end

  it 'retains whitespace control between attributes and the output marker' do
    tag = described_class.parse('%span{ title: title }><= name').value.body.first
    expect(tag.whitespace_control_location.slice).to eq('><')
    expect(tag.body.first.slice).to eq('name')
  end

  it 'does not inspect the body of a filter' do
    source = ":css\r\n  .class {\r\n    =ignored\r\n  }\r\n%p=title"
    filter = described_class.parse(source).value.body.first
    expect(filter.name).to eq('css')
    expect(filter.slice).to end_with('  }')
    expect(Hamli::Linter.new.call(source).corrected).to eq(source.sub('=title', '= title'))
  end

  it 'distinguishes HTML comments from silent comments' do
    tree = described_class.parse("/[if IE]\n  %p= title\n-# hidden\n  %p= ignored").value
    expect(tree.body.map(&:class)).to eq([Hamli::HtmlCommentNode, Hamli::HamlCommentNode])
    expect(tree.each_descendant(type: Hamli::OutputNode).map(&:slice)).to eq(['title'])
  end

  it 'keeps entities, escaped text and trailing spaces out of scripts' do
    result = described_class.parse("&nbsp;\n\\- literal\n%ul  \n  %li Item")
    expect(result.errors).to be_empty
    expect(result.value.each_descendant(type: Hamli::ScriptNode).to_a).to be_empty
    expect(result.value.body.last.body.first.name).to eq('li')
  end

  it 'finds nested Ruby and skips escaped delimiters in multibyte text' do
    source = '%p 名 #{items.map { |item| item.name }} \#{ignored} #{user["}"]}'
    parts = described_class.parse(source).value.each_descendant(type: Hamli::InterpolationNode)
    expect(parts.map { |part| part.content_location.slice }).to eq(['items.map { |item| item.name }', 'user["}"]'])
  end

  it 'retains the full HTML attribute group without losing Ruby after it' do
    source = '%p(title="a) #{fn("x")}" disabled)= value'
    tag = described_class.parse(source).value.body.first
    expect(tag.attributes.first).to be_a(Hamli::HtmlAttributesNode)
    expect(tag.attributes.first.content_location.slice).to eq('title="a) #{fn("x")}" disabled')
    expect(tag.body.first.slice).to eq('value')
  end

  [['(disabled)', '{ title: title }'], ['{ title: title }', '(disabled)']].each do |groups|
    it "keeps mixed attributes in source order for #{groups.join}" do
      source = "%p.notice#{groups.join}>=title"
      result = described_class.parse(source)
      tag = result.value.body.first
      expect(tag.attributes.map(&:slice)).to eq(['.notice', *groups])
      expect(tag.whitespace_control_location.slice).to eq('>')
    end

    it "handles the script following #{groups.join}" do
      source = "%p.notice#{groups.join}>=title"
      result = described_class.parse(source)
      expect(result.errors).to be_empty
      expect(ExpressionRanges.prototype(result.value)).to eq(ExpressionRanges.haml(Haml::Parser.new({}).call(source)))
      expect(Hamli::Linter.new.call(source).corrected).to eq(source.sub('=title', '= title'))
    end
  end

  it 'disables edits when the second attribute group is incomplete' do
    source = "%p(disabled){ title: title\n%h2=title"
    expect(described_class.parse(source).errors).not_to be_empty
    expect(Hamli::Linter.new.call(source).corrected).to eq(source)
  end

  it 'disables edits on incomplete HTML attributes' do
    source = "%p(title=\"broken)\n%h2=title"
    report = Hamli::Linter.new.call(source)
    expect(report.errors.size).to eq(1)
    expect(report.corrected).to eq(source)
  end

  it 'matches Haml on interpolated text, including escapes' do
    source = '%p Hello #{user.name}, \#{ignored} #{count}'
    expected = ExpressionRanges.haml(Haml::Parser.new({}).call(source))
    expect(ExpressionRanges.prototype(described_class.parse(source).value)).to eq(expected)
  end
end
