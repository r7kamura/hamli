# frozen_string_literal: true

require 'haml'
require 'hamli/tilt'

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
end
