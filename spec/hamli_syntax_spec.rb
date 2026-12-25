# frozen_string_literal: true

require 'haml'
require 'hamli'
require 'hamli/tilt'
require_relative 'support/expression_ranges'

RSpec.describe Hamli do
  {
    '%p(a="1")' => ['#b', '(b="1")', '.b'],
    '%p<' => ['#b', '(b="1")', '.b', '{b: 1}'],
    '%p>' => ['#b', '(b="1")', '.b', '{b: 1}'],
    '%p[nil]' => ['#b', '.b'],
    '%p{a: 1}' => ['#b', '.b', '{b: 1}']
  }.each do |prefix, bodies|
    bodies.each do |body|
      context "with #{prefix}#{body}" do
        let(:source) do
          prefix + body
        end

        it 'renders the adjacent text like Haml' do
          expect(Hamli::Template.new { source }.render).to eq(Haml::Template.new { source.dup }.render)
        end

        it 'starts the text immediately after the tag' do
          tag = described_class.parse(source).document.body.first
          expect(tag.slice).to eq(prefix)
          expect(tag.body.first).to be_a(Hamli::TextNode)
          expect(tag.body.first.location.start_byte_offset).to eq(prefix.bytesize)
          expect(tag.body.first.slice).to eq(body)
        end
      end
    end
  end

  it 'rejects interpolation in place of an id' do
    result = described_class.parse('%p#{x}')
    expect(result.errors.map(&:message)).to eq(['unsupported syntax'])
    expect(result.errors.first.location.slice).to eq('#{x}')
  end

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

  ['[user["]"]]', '[user["["]]', '[users[keys[0]], :row]'].each do |reference|
    context "with object reference #{reference}" do
      let(:result) do
        described_class.parse("%p#{reference} hi")
      end

      it 'locates the entire reference and its content' do
        node = result.document.body.first.attributes.first
        expect(result).to be_success
        expect(node).to be_a(Hamli::ObjectReferenceNode)
        expect(node.slice).to eq(reference)
        expect(node.content_location.slice).to eq(reference[1...-1])
      end

      it 'keeps the following text separate' do
        expect(result.document.body.first.body.first.slice).to eq('hi')
      end
    end
  end

  ['[user["]', '[user["]"]', '[users[0]'].each do |reference|
    context "with unclosed object reference #{reference}" do
      let(:result) do
        described_class.parse("%p#{reference}\n%em next")
      end

      it 'reports the opening bracket' do
        expect(result).not_to be_success
        expect(result.errors.map(&:message)).to eq(['unclosed object reference'])
        expect(result.errors.first.location.start_byte_offset).to eq(2)
        expect(result.errors.first.location.slice).to eq('[')
      end

      it 'skips the incomplete reference and resumes on the next line' do
        expect(result.document.body.first.attributes).to be_empty
        expect(result.document.body.last.body.first.slice).to eq('next')
      end
    end
  end

  it 'rejects an incomplete expression inside a closed object reference' do
    result = described_class.parse('%p[user.fetch(] hi')
    expect(result.errors.map(&:message)).to eq(['invalid object reference'])
    expect(result.errors.first.location.slice).to eq('[user.fetch(]')
    expect(result.document.body.first.attributes).to be_empty
  end

  it 'retains expressions inside HTML attributes in source order' do
    source = '%a(href=@url title="名前 #{user["name"]} \#{literal}" disabled lang=language)'
    group = described_class.parse(source).document.body.first.attributes.first
    expect(group.each_descendant(type: Hamli::RubyExpressionNode).map { |node| node.content_location.slice }).to eq(['@url', 'user["name"]', 'language'])
  end

  it 'finds Ruby inside a JavaScript filter without interpreting its body as tags' do
    source = ":javascript\n  %p=ignored\n  say(\"\#{user.name}\", \"\\\#{ignored}\")\n%p=title"
    tree = described_class.parse(source).document
    expect(tree.body.first.children.map(&:slice)).to eq(['#{user.name}'])
    expect(tree.body.first.children.first.location.start_line).to eq(3)
    expect(tree.each_descendant(type: Hamli::OutputNode).map(&:slice)).to eq(['title'])
  end

  it 'leaves Ruby string interpolation to the Ruby parser' do
    filter = described_class.parse(":ruby\n  puts \"\#{user.name}\"").document.body.first
    expect(filter.children).to be_empty
  end

  it 'keeps the original range of pipe-continued attributes' do
    source = "%input{ |\n  type: \"checkbox\" |\n} |"
    attributes = described_class.parse(source).document.body.first.attributes.first

    expect(attributes.slice).to eq("{ |\n  type: \"checkbox\" |\n}")
    expect(attributes.location).to have_attributes(start_byte_column: 6, end_line: 3, end_byte_column: 1)
  end

  it 'keeps the original range of a pipe-continued interpolation' do
    source = "x = \#{ \"a\". |\n  upcase } |"
    expression = described_class.parse(source).document.body.first.body.first

    expect(expression.content_location.slice).to eq(" \"a\". |\n  upcase ")
    expect(expression.location).to have_attributes(start_byte_column: 4, end_line: 2, end_byte_column: 10)
  end

  it 'keeps pipe-continued text together without treating it as another script' do
    source = "%p Hello |\n  =name \#{name} |\n%p=title"
    result = described_class.parse(source)
    expect(result.errors).to be_empty
    expect(result.document.each_descendant(type: Hamli::InterpolationNode).first.location.start_line).to eq(2)
    expect(result.document.each_descendant(type: Hamli::OutputNode).map(&:slice)).to eq(['title'])
  end

  it 'distinguishes Ruby comments from silent Haml comments' do
    source = "- # rubocop:disable Style/StringLiterals\n-# hidden"
    result = described_class.parse(source)
    expect(result.errors).to be_empty
    expect(result.document.body.map(&:class)).to eq([Hamli::ControlNode, Hamli::HamlCommentNode])
    expect(result.document.body.first.ruby_source).to eq('# rubocop:disable Style/StringLiterals')
  end

  it 'keeps tab indentation across a filter and its sibling' do
    source = "%div\n\t:plain\n\t\tHello\n\t%p=name"
    result = described_class.parse(source)
    expect(result.errors).to be_empty
    expect(result.document.body.first.body.map(&:class)).to eq([Hamli::FilterNode, Hamli::TagNode])
    expect(ExpressionRanges.hamli(result.document)).to eq(ExpressionRanges.haml(Haml::Parser.new({}).call(source)))
  end

  ['%p[@user', '%p[a][b]', "%div\n \t%p", "%div\n\t%p\n %p"].each do |invalid|
    it "reports an error for #{invalid.inspect}" do
      source = "#{invalid}\n%p=name"
      result = described_class.parse(source)
      expect(result.errors).not_to be_empty
    end
  end

  ['== Hello #{name}', '%p!== Hello #{name}', '&== Hello #{name}', '\= #{name}', '! #{name}'].each do |source|
    it "matches Haml for #{source}" do
      result = described_class.parse(source)
      expect(result.errors).to be_empty
      expect(ExpressionRanges.hamli(result.document)).to eq(ExpressionRanges.haml(Haml::Parser.new({}).call(source)))
    end
  end
end
