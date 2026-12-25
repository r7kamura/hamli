# frozen_string_literal: true

require 'haml'
require 'hamli'

RSpec.describe Hamli::HashAttributesNode do
  [
    '{ title: "}" }',
    '{ data: { user: user.id } }',
    '{ class: "item-#{item.id}" }',
    '{ value: items.map { |item| item.name } }',
    '{ defaults, class: "foo" }',
    '{ value: -> { 2 } }',
    '{ value: %q[}] }',
    '{ pattern: /[}]/ }'
  ].each do |attributes|
    it "finds the same boundary as Haml for #{attributes}" do
      source = "%p.note#{attributes}= title"
      expected = Haml::Parser.new({}).call(source).children.first
      tag = Hamli.parse(source).document.body.first
      expect(tag.attributes.last.slice).to eq(expected.value[:dynamic_attributes].old)
      expect(tag.body.first.slice).to eq('title')
    end
  end

  it 'preserves byte offsets through CRLF, multibyte text and comments' do
    attributes = "{\r\n  title: '名前', # }\r\n  data: { key: 1 }\r\n}"
    source = "%p 日本語\r\n%a#{attributes}= label"
    group = Hamli.parse(source).document.each_descendant(type: described_class).first
    expect(group.slice).to eq(attributes)
    expect(group.content_location.slice).to eq(attributes[1...-1])
  end

  ["\n", "\r\n"].each do |newline|
    it "preserves the hash and following tag positions with #{newline.inspect} line endings" do
      attributes = ['{title: "日", |', '  id: "本"}'].join(newline)
      tag, sibling = Hamli.parse("%p#{attributes} 本文 |#{newline}%q 後").document.body

      expect(tag.attributes.first).to have_attributes(slice: attributes, ruby_source: '{title: "日", id: "本"}')
      expect(sibling.slice).to eq('%q')
      expect(sibling.location).to have_attributes(start_line: 3, start_byte_column: 0)
    end
  end

  it 'keeps the closing slash separate' do
    tag = Hamli.parse('%meta{ name: "viewport" }/').document.body.first
    expect(tag.attributes.first.slice).to eq('{ name: "viewport" }')
    expect(tag).to be_self_closing
  end

  it 'keeps the hash after shorthand attributes' do
    tag = Hamli.parse('%div#post.card{ data: opts }=title').document.body.first
    expect(tag.attributes.map(&:slice)).to eq(['#post', '.card', '{ data: opts }'])
  end

  it 'retains div when a hash is its only attribute' do
    source = '%div{ class: classes }'
    expect(Hamli.parse(source).document.body.first).not_to be_implicit
  end

  it 'recovers the next sibling when the group never closes' do
    result = Hamli.parse("%p{ title: '}'\n%span{ class: css }= name")
    expect(result.errors.map { |error| error.location.start_line }).to eq([1])
    expect(result.document.body.last.body.first.slice).to eq('name')
  end
end
