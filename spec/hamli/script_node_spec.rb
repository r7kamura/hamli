# frozen_string_literal: true

require 'hamli'

RSpec.describe Hamli::ScriptNode do
  it 'preserves original byte offsets across CRLF and multibyte text' do
    code = "helper(名前,\r\n    値)"
    source = "%h2 見出し\r\n%p= #{code}\r\n= footer"
    script = Hamli.parse(source).document.each_descendant(type: described_class).first
    expect(script.slice).to eq(code)
    expect(script.location.start_byte_offset).to eq(source.byteindex(code))
  end

  it 'retains pipe markers in the source and leaves the next sibling intact' do
    tree = Hamli.parse("= foo |\n  bar |\n= footer").document
    expect(tree.body.map(&:slice)).to eq(["foo |\n  bar |", 'footer'])
    expect(tree.body.map(&:ruby_source)).to eq(['foo bar', 'footer'])
  end

  it 'locates the marker separately from a multiline expression' do
    text = "=helper(a,\n      b)\n"
    script = Hamli.parse(text).document.body.first
    expect(script.operator_location.slice).to eq('=')
    expect(script.slice).to eq("helper(a,\n      b)")
  end

  it 'locates script markers separately from Ruby code' do
    tree = Hamli.parse("- if ok\n  %p=  title").document
    scripts = tree.each_descendant(type: described_class)
    expect(scripts.map { |script| script.operator_location.slice }).to eq(%w[- =])
    expect(scripts.map(&:slice)).to eq(['if ok', 'title'])
  end
end
