# frozen_string_literal: true

require 'haml'
require 'hamli'
require_relative '../support/expression_ranges'

RSpec.describe Hamli::ScriptNode do
  {
    'comma continuations on output tags' => "%p= helper(a,  \n       b,\n       c)\n%hr",
    'blank lines in silent scripts' => "- items = [one,\n\n   two]\n= items",
    'interpolation in Ruby strings' => '= t("key.#{user.id}")',
    'interpolation in silent scripts' => '- label = "#{name}!"',
    'pipe continuations' => "= helper(  |\n  a, b) |\n%p done",
    'a block with spaced parameters' => "- items.each do | item |\n  = item",
    'predicates before commas' => "= helper(item.valid?,\n  other)",
    'character literals' => "= ?,\n= ?\\,\n= value",
    'continuation before nested content' => "- helper a,\n    b do\n  %b= title\n= footer"
  }.each do |name, source|
    it "matches Haml for #{name}" do
      expected = ExpressionRanges.haml(Haml::Parser.new({}).call(source))
      result = Hamli.parse(source)
      expect(result.errors).to be_empty
      expect(ExpressionRanges.hamli(result.document)).to eq(expected)
    end
  end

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

  it 'reports a dangling comma' do
    result = Hamli.parse("=foo,\n")
    expect(result.errors.map(&:message)).to eq(['expected Ruby continuation'])
  end

  it 'reports incomplete interpolation in Haml text' do
    expect(Hamli.parse('%p Hello #{name')).not_to be_success
  end
end
