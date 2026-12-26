# frozen_string_literal: true

require 'haml'
require 'hamli'
require_relative 'support/expression_ranges'
require_relative 'support/parser_samples'

RSpec.describe Hamli do
  describe 'Ruby expressions' do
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
        result = described_class.parse(source)
        expect(result.errors).to be_empty
        expect(ExpressionRanges.hamli(result.document)).to eq(expected)
      end
    end

    [['(disabled)', '{ title: title }'], ['{ title: title }', '(disabled)']].each do |groups|
      it "handles the script following #{groups.join}" do
        source = "%p.notice#{groups.join}>=title"
        result = described_class.parse(source)
        expect(result.errors).to be_empty
        expect(ExpressionRanges.hamli(result.document)).to eq(ExpressionRanges.haml(Haml::Parser.new({}).call(source)))
      end
    end

    it 'matches Haml on interpolated text, including escapes' do
      source = '%p Hello #{user.name}, \#{ignored} #{count}'
      expected = ExpressionRanges.haml(Haml::Parser.new({}).call(source))
      expect(ExpressionRanges.hamli(described_class.parse(source).document)).to eq(expected)
    end
  end

  describe 'inline text' do
    {
      '%span{a: 2}a' => 'a',
      '%span\\    foo' => '\\    foo',
      '%span!hello' => 'hello',
      '%span&nbsp;' => 'nbsp;',
      '%span &nbsp;' => '&nbsp;'
    }.each do |source, text|
      it "locates the inline text in #{source.inspect}" do
        expected = Haml::Parser.new({}).call(source).children.first
        result = described_class.parse(source)
        expect(result.errors).to be_empty
        expect(result.document.body.first.body.first.slice).to eq(text)
        expect(expected.value[:value]).to eq(text)
      end
    end
  end

  describe 'invalid syntax' do
    ['.', '.#', '.() a', '.= a', '.{} a', '- end', "%p(foo=\nbar)", "%p\n  :plain\n     bar\n   \t  baz"].each do |source|
      it "reports invalid syntax in #{source.inspect}" do
        expect { Haml::Parser.new({}).call(source) }.to raise_error(Haml::SyntaxError)
        expect(described_class.parse(source)).not_to be_success
      end
    end
  end

  describe 'script continuations' do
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
        result = described_class.parse(source)
        expect(result.errors).to be_empty
        expect(ExpressionRanges.hamli(result.document)).to eq(expected)
      end
    end
  end

  describe 'attribute hash boundaries' do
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
        tag = described_class.parse(source).document.body.first
        expect(tag.attributes.last.slice).to eq(expected.value[:dynamic_attributes].old)
        expect(tag.body.first.slice).to eq('title')
      end
    end
  end

  describe 'mixed attribute groups' do
    ['(disabled)', '[@users[index], :row]', '{ title: title }'].permutation.each do |groups|
      context "with #{groups.join}" do
        let(:source) do
          "%p#{groups.join}=name"
        end

        let(:tag) do
          described_class.parse(source).document.body.first
        end

        it 'keeps attribute groups in source order' do
          expect(tag.attributes.map(&:slice)).to eq(groups)
        end

        it 'matches the Haml object reference' do
          expected = Haml::Parser.new({}).call(source).children.first
          reference = tag.each_child(type: Hamli::ObjectReferenceNode).first
          expect(reference.slice).to eq(expected.value[:object_ref])
          expect(reference.content_location.slice).to eq('@users[index], :row')
        end

        it 'locates the script after the groups' do
          expect(tag.body.first.slice).to eq('name')
        end
      end
    end
  end

  describe 'indentation and output markers' do
    it 'keeps tab indentation across a filter and its sibling' do
      source = "%div\n\t:plain\n\t\tHello\n\t%p=name"
      result = described_class.parse(source)
      expect(result.errors).to be_empty
      expect(result.document.body.first.body.map(&:class)).to eq([Hamli::FilterNode, Hamli::TagNode])
      expect(ExpressionRanges.hamli(result.document)).to eq(ExpressionRanges.haml(Haml::Parser.new({}).call(source)))
    end

    ['== Hello #{name}', '%p!== Hello #{name}', '&== Hello #{name}', '\= #{name}', '! #{name}'].each do |source|
      it "matches Haml for #{source}" do
        result = described_class.parse(source)
        expect(result.errors).to be_empty
        expect(ExpressionRanges.hamli(result.document)).to eq(ExpressionRanges.haml(Haml::Parser.new({}).call(source)))
      end
    end
  end
end
