# frozen_string_literal: true

require 'haml'
require 'hamli/linter'
require_relative 'support/expression_ranges'

RSpec.describe Hamli do
  ['(disabled)', '[@users[index], :row]', '{ title: title }'].permutation.each do |groups|
    context "with #{groups.join}" do
      let(:source) do
        "%p#{groups.join}=name"
      end

      let(:tag) do
        described_class.parse(source).value.body.first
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

      it 'corrects the script after the groups' do
        expect(Hamli::Linter.new.call(source).corrected).to eq(source.sub('=name', '= name'))
      end
    end
  end

  it 'retains expressions inside HTML attributes in source order' do
    source = '%a(href=@url title="名前 #{user["name"]} \#{literal}" disabled lang=language)'
    group = described_class.parse(source).value.body.first.attributes.first
    expect(group.each_descendant(type: Hamli::RubyExpressionNode).map { |node| node.content_location.slice }).to eq(['@url', 'user["name"]', 'language'])
  end

  it 'finds Ruby inside a JavaScript filter without interpreting its body as tags' do
    source = ":javascript\n  %p=ignored\n  say(\"\#{user.name}\", \"\\\#{ignored}\")\n%p=title"
    filter = described_class.parse(source).value.body.first
    expect(filter.children.map(&:slice)).to eq(['#{user.name}'])
    expect(filter.children.first.location.start_line).to eq(3)
    expect(Hamli::Linter.new.call(source).corrected).to eq(source.sub('=title', '= title'))
  end

  it 'leaves Ruby string interpolation to the Ruby parser' do
    filter = described_class.parse(":ruby\n  puts \"\#{user.name}\"").value.body.first
    expect(filter.children).to be_empty
  end

  it 'keeps pipe-continued text together without treating it as another script' do
    source = "%p Hello |\n  =name \#{name} |\n%p=title"
    result = described_class.parse(source)
    expect(result.errors).to be_empty
    expect(result.value.each_descendant(type: Hamli::InterpolationNode).first.location.start_line).to eq(2)
    expect(Hamli::Linter.new.call(source).corrected).to eq(source.sub('=title', '= title'))
  end

  it 'distinguishes Ruby comments from silent Haml comments' do
    source = "- # rubocop:disable Style/StringLiterals\n-# hidden"
    result = described_class.parse(source)
    expect(result.errors).to be_empty
    expect(result.value.body.map(&:class)).to eq([Hamli::ControlNode, Hamli::HamlCommentNode])
    expect(result.value.body.first.ruby_source).to eq('# rubocop:disable Style/StringLiterals')
  end

  it 'keeps tab indentation across a filter and its sibling' do
    source = "%div\n\t:plain\n\t\tHello\n\t%p=name"
    result = described_class.parse(source)
    expect(result.errors).to be_empty
    expect(result.value.body.first.body.map(&:class)).to eq([Hamli::FilterNode, Hamli::TagNode])
    expect(ExpressionRanges.prototype(result.value)).to eq(ExpressionRanges.haml(Haml::Parser.new({}).call(source)))
  end

  ['%p[@user', '%p[a][b]', "%div\n \t%p", "%div\n\t%p\n %p"].each do |invalid|
    it "prevents autocorrection after #{invalid.inspect}" do
      source = "#{invalid}\n%p=name"
      report = Hamli::Linter.new.call(source)
      expect(report.errors).not_to be_empty
      expect(report.corrected).to eq(source)
    end
  end

  ['== Hello #{name}', '%p!== Hello #{name}', '&== Hello #{name}', '\= #{name}', '! #{name}'].each do |source|
    it "matches Haml for #{source}" do
      result = described_class.parse(source)
      expect(result.errors).to be_empty
      expect(ExpressionRanges.prototype(result.value)).to eq(ExpressionRanges.haml(Haml::Parser.new({}).call(source)))
      expect(Hamli::Linter.new.call(source).corrected).to eq(source)
    end
  end
end
