# frozen_string_literal: true

require 'hamli'

RSpec.describe Hamli::Node do
  let(:document) do
    Hamli.parse("%article.foo#post\n  %h2=  title\n  .body text").document
  end

  let(:article) do
    document.children.first
  end

  it 'includes attributes before body nodes in the direct children' do
    expect(article.body.map(&:slice)).to eq(%w[%h2 .body])
    expect(article.children).to eq(article.attributes + article.body)
    expect(article.each_child.to_a).to eq(article.children)
    expect(article.each_child(type: Hamli::TagNode).to_a).to eq(article.body)
    expect(document.each_child(type: Hamli::TagNode).to_a).to eq([article])
  end

  it 'excludes self and visits descendants in source order' do
    expect(article.each_descendant.map(&:slice)).to eq(%w[.foo #post %h2 title .body .body text])
    expect(document.each_descendant.first).to equal(article)
    expect(article.each_descendant(type: Hamli::TagNode).to_a).to eq(article.body)
  end

  it 'yields nothing for leaves' do
    attribute = document.children.first.attributes.first
    expect(attribute.children).to be_empty
    expect(attribute.each_child.to_a).to be_empty
    expect(attribute.each_descendant.to_a).to be_empty
  end

  it 'filters across non-matching ancestors and accepts only keyword arguments' do
    tags = []
    document.each_descendant(type: Hamli::TagNode) { |tag| tags << tag.name }
    expect(tags).to eq(%w[article h2 div])
    expect(document.each_descendant(type: Hamli::OutputNode).map(&:slice)).to eq(['title'])
    expect { document.each_descendant(Hamli::TagNode) }.to raise_error(ArgumentError)
  end
end
