# frozen_string_literal: true

require 'haml'
require_relative 'support/template_rendering'

RSpec.describe Hamli do
  include TemplateRendering

  ["\n", "\r\n"].each do |newline|
    context "with #{newline.inspect} line endings" do
      define_method(:render_lines) do |*lines, **locals|
        render(lines.join(newline), **locals)
      end

      [
        ['/ x |'],
        ['/ x |', '  y |', '%p next'],
        ['/ x |', '  #{name} |'],
        ['/ |', '  %p body'],
        ['/[if IE] |', '  %p body'],
        ['/[if |', '  IE] |', '  %p body'],
        ['/[if IE] x |', '  #{name} |'],
        ['/![if IE] x |', '  y |'],
        ['/ | literal'],
        ['/[[if IE]]', '  %span hello', '  world'],
        ['/[[if IE]] a'],
        ['/[]'],
        ['/![[if IE]]', '  %p a'],
        ['/[[[if IE]]]'],
        ['/[[if |', '  IE]] |', '  %p body'],
        ['/[[if IE]] |', '  %p body'],
        ['/[[日本 IE]] \#{name}'],
        ['%p{a: 1}', "  \t"],
        ['%div', "\t  ", '  %p body']
      ].each do |lines|
        it "matches Haml for #{lines.inspect}" do
          source = lines.join(newline)
          expected = Haml::Template.new { source.dup }.render(Object.new, name: '<&')
          expect(render(source, name: '<&')).to eq(expected)
        end
      end

      { ' 本文' => '本文', '= 1' => '1', '' => '' }.each do |suffix, content|
        it "renders pipe-continued hash attributes followed by #{suffix.inspect}" do
          html = render_lines('%p{title: "日", |', "  id: \"本\"}#{suffix} |", '%q 後')
          expect(html).to eq("<p id=\"本\" title=\"日\">#{content}</p>\n<q>後</q>\n")
        end
      end

      it 'keeps each iteration separated before an outer-trimmed tag' do
        expect(render_lines('- xs.each do |i|', '  %i= i', '%b> B', xs: [1, 2])).to eq("<i>1</i>\n<i>2</i>\n<b>B</b>")
      end

      it 'keeps the newline after unless before an outer-trimmed tag' do
        expect(render_lines('- unless false', '  A', '%b> B')).to eq("A\n<b>B</b>")
      end

      it 'trims nested if branches before an outer-trimmed tag' do
        expect(render_lines('- if true', '  - if true', '    A', '%b> B')).to eq('A<b>B</b>')
      end

      it 'keeps the previous branch separate from an outer-trimmed tag in else' do
        expect(render_lines('- if true', '  A', '- else', '  %b> B')).to eq("A\n")
      end

      it 'trims a conditional body inside pre' do
        expect(render_lines('%pre', '  A', '  - if true', '    B', '  C')).to eq("<pre>A\nBC</pre>\n")
      end

      it 'keeps the newline before an empty else when text follows inside textarea' do
        expect(render_lines('%textarea', '  - if true', '    B', '  - else', '    -# empty', '  C')).to eq("<textarea>B\nC</textarea>\n")
      end

      it 'keeps the newline in a nested conditional before the outer else' do
        lines = ['%pre', '  - if true', '    - if true', '      B', '    - else', '      D', '  - else', '    E', '  C']
        expect(render_lines(*lines)).to eq("<pre>B\nC</pre>\n")
      end

      it 'trims the last branch before more text inside a compact tag' do
        expect(render_lines('%span<', '  - if false', '    A', '  - else', '    B', '  C')).to eq("<span>BC</span>\n")
      end

      it 'trims each iteration inside pre before more text' do
        expect(render_lines('%pre', '  - 2.times do', '    %i B', '  C')).to eq("<pre><i>B</i><i>B</i>C</pre>\n")
      end

      it 'keeps the newline before a skipped loop inside pre' do
        expect(render_lines('%pre', '  A', '  - 0.times do', '    B', '  C')).to eq("<pre>A\nC</pre>\n")
      end

      it 'trims a nested comment inside textarea' do
        expect(render_lines('%textarea', '  /', '    B', '  C')).to eq("<textarea><!--B-->\nC</textarea>\n")
      end

      it 'keeps the last space of continued text' do
        expect(render_lines('one |', '  two |', '%b> B')).to eq('one two <b>B</b>')
      end

      it 'keeps the content newline of an interpolated plain filter' do
        expect(render_lines(':plain', '  t #{x}', '%b> B', x: 'X')).to eq("t X\n<b>B</b>")
      end

      it 'trims the captured body inside a compact tag' do
        expect(render_lines('%p<', '  != wrap.call do', '    A', wrap: ->(&block) { "[#{block.call}]" })).to eq("<p>[A]</p>\n")
      end

      it 'discards pending text and attributes when an attribute raises in a capture' do
        lines = ['= wrap.call do', '  before', '  %i{x: fail_value.call}', '- rescue', '  recovered']
        expect(render_lines(*lines, fail_value: -> { raise }, wrap: ->(&block) { block.call })).to eq("recovered\n")
      end

      it 'groups consecutive tags with dynamic attributes in each yield' do
        lines = ['= twice.call do', '  %b{x: value}', '  %i{x: value,', '    y: fail_value.call}', '- rescue', '  recovered']
        twice = ->(&block) { [block.call, block.call].join('|') }

        expect(render_lines(*lines, fail_value: -> { raise }, twice:, value: 1)).to eq("recovered\n|recovered\n")
      end

      it 'keeps the prefix already written inside a nested begin' do
        lines = ['= wrap.call do', '  - begin', '    before', '    %i{x: fail_value.call}', '  - rescue', '    recovered']

        expect(render_lines(*lines, fail_value: -> { raise }, wrap: ->(&block) { block.call })).to eq("before\n&lt;i x=&quot;recovered\n")
      end

      it 'keeps text before a silent raise in a capture' do
        lines = ['= wrap.call do', '  before', '  - raise', '- rescue', '  recovered', '- ensure', '  done']
        expect(render_lines(*lines, wrap: ->(&block) { block.call })).to eq("before\nrecovered\ndone\n")
      end

      it 'stops trimming at a Haml comment' do
        expect(render_lines('A', '-# hidden', '%b> B')).to eq("A\n<b>B</b>")
      end
    end
  end
end
