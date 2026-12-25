# frozen_string_literal: true

require 'hamli'

RSpec.describe 'Hamli::Parser' do
  let(:template) do
    "\uFEFF%p 猫\n"
  end

  it 'preserves the input including the byte order mark' do
    expect(Hamli.parse(template).document.slice).to eq(template)
  end

  it 'keeps the original tag offsets' do
    tag = Hamli.parse(template).document.body.first
    expect(tag.slice).to eq('%p')
    expect(tag.location.start_byte_offset).to eq(3)
    expect(tag.location.start_character_offset).to eq(1)
  end

  it 'keeps the original text offsets' do
    tag = Hamli.parse(template).document.body.first
    expect(tag.body.first.location.start_byte_offset).to eq(6)
    expect(tag.body.first.location.start_character_offset).to eq(4)
  end

  it 'recognizes binary input and a mark without a template' do
    expect(Hamli.parse("\uFEFF!!!".b).document.body.first).to be_a(Hamli::DoctypeNode)
    expect(Hamli.parse("\uFEFF-# comment").document.body.first).to be_a(Hamli::HamlCommentNode)
    expect(Hamli.parse("\uFEFF").document.body).to be_empty
  end

  it 'excludes the mark from filter indentation' do
    source = ":plain\n  \n  example\n"
    filter = Hamli.parse("\uFEFF#{source}").document.body.first
    expect(filter.body_indentation).to eq(2)
    expect(filter.name_location.slice).to eq('plain')
    expect(Hamli.compile("\uFEFF#{source}")).to eq(Hamli.compile(source))
  end

  it 'ignores only one mark at the start of the file' do
    expect(Hamli.parse("\n\uFEFF%p").document.body.first).to be_a(Hamli::TextNode)
    source = "\uFEFF\uFEFF%p"
    expect(Hamli.parse(source).document.body.first).to be_a(Hamli::TextNode)
    expect(Hamli.compile(source)).to include('%p')
  end
end
