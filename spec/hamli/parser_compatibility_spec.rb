# frozen_string_literal: true

require 'haml'
require 'hamli'
require_relative '../support/parser_samples'
require_relative '../support/expression_ranges'

RSpec.describe 'Hamli::Parser' do
  {
    'an empty control line' => "-\n= title",
    'a comment in an output line' => '= # comment',
    'an initial pipe in an output tag' => "%p= |\n  title |",
    'post list' => ParserSamples::ASCII,
    'post list with multibyte text' => ParserSamples::JAPANESE,
    'consecutive lists' => ParserSamples::JAPANESE * 2,
    'conditional branches' => "- if user\n  = user.name\n- else\n  = guest_name\n",
    'nested blocks' => "- groups.each do |group|\n  - group.users.each do |user|\n    %p= user.name\n"
  }.each do |name, source|
    it "extracts the same Ruby as Haml for #{name}" do
      expected = ExpressionRanges.haml(Haml::Parser.new({}).call(source))
      result = Hamli.parse(source)
      expect(result.errors).to be_empty
      expect(ExpressionRanges.hamli(result.document)).to eq(expected)
    end
  end

  {
    '%span{a: 2}a' => 'a',
    '%span\\    foo' => '\\    foo',
    '%span!hello' => 'hello',
    '%span&nbsp;' => 'nbsp;',
    '%span &nbsp;' => '&nbsp;'
  }.each do |source, text|
    it "locates the inline text in #{source.inspect}" do
      expected = Haml::Parser.new({}).call(source).children.first
      result = Hamli.parse(source)
      expect(result.errors).to be_empty
      expect(result.document.body.first.body.first.slice).to eq(text)
      expect(expected.value[:value]).to eq(text)
    end
  end

  ['.', '.#', '.() a', '.= a', '.{} a', '- end', "%p(foo=\nbar)", "%p\n  :plain\n     bar\n   \t  baz"].each do |source|
    it "reports invalid syntax in #{source.inspect}" do
      expect { Haml::Parser.new({}).call(source) }.to raise_error(Haml::SyntaxError)
      expect(Hamli.parse(source)).not_to be_success
    end
  end

  it 'allows mixed whitespace after the filter indentation' do
    expect(Hamli.parse("%p\n  :plain\n    text\n    \tmore")).to be_success
  end
end
