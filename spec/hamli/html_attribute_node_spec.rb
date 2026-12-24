# frozen_string_literal: true

require 'hamli/linter'

RSpec.describe Hamli::HtmlAttributeNode do
  let(:source) do
    "%a.button#home(href = @url\r\n  disabled title='日本語' title=\"Hi \#{user.name}\")=label"
  end

  let(:tag) do
    Hamli.parse(source).value.body.first
  end

  let(:attributes) do
    tag.each_child(type: Hamli::HtmlAttributesNode).first.attributes
  end

  it 'distinguishes shorthand classes and IDs from HTML attributes' do
    expect(tag.each_child(type: Hamli::ClassNode).map(&:value)).to eq(['button'])
    expect(tag.each_child(type: Hamli::IdNode).map(&:value)).to eq(['home'])
    expect(tag.each_descendant(type: described_class).to_a).to eq(attributes)
  end

  it 'preserves duplicates and limits each span to its attribute' do
    expect(attributes.map(&:name)).to eq(%w[href disabled title title])
    expect(attributes.map(&:slice)).to eq(['href = @url', 'disabled', "title='日本語'", 'title="Hi #{user.name}"'])
  end

  it 'exposes the operator and unquoted expression separately' do
    attribute = attributes.first
    expect(attribute.name_location.slice).to eq('href')
    expect(attribute.operator_location.slice).to eq('=')
    expect(attribute.value).to be_a(Hamli::RubyExpressionNode)
    expect(attribute.children.map(&:slice)).to eq(['@url'])
  end

  it 'retains a boolean attribute without inventing a value' do
    expect(attributes[1].operator_location).to be_nil
    expect(attributes[1].value).to be_nil
    expect(attributes[1].children).to be_empty
  end

  it 'locates both quotes around multibyte text' do
    value = attributes[2].value
    expect(value).to be_an_instance_of(Hamli::StringNode)
    expect(value.opening_location.slice).to eq("'")
    expect(value.content_location.slice).to eq('日本語')
    expect(value.closing_location.slice).to eq("'")
  end

  it 'visits interpolations through their enclosing string' do
    value = attributes.last.value
    expect(value).to be_a(Hamli::InterpolatedStringNode)
    expect(value.children.first.content_location.slice).to eq('user.name')
    expect(value.children.first.location.start_line).to eq(2)
  end

  it 'limits script spacing edits to the following script' do
    expect(Hamli::Linter.new.call(source).corrected).to eq(source.sub('=label', '= label'))
  end
end
