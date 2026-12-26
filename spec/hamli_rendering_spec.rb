# frozen_string_literal: true

require 'active_support/core_ext/string/output_safety'
require_relative 'support/template_rendering'

RSpec.describe Hamli do
  include TemplateRendering

  describe 'tags and text' do
    {
      'a conditional comment' => ["/[if IE]\n  %p a\nb", "<!--[if IE]>\n<p>a</p>\n<![endif]-->\nb\n"],
      'a trimmed tag at the start of a branch' => ["a\n- if true\n  %b> c", 'a<b>c</b>'],
      'an empty else' => ["- if false\n  a\n- else\nb", "b\n"],
      'code content without extra newlines' => ["%code\n  a\n  b", "<code>a\nb</code>\n"],
      'quotes in a literal' => [%q(= "'>\""), "&#39;&gt;&quot;\n"]
    }.each do |name, (source, html)|
      it "renders #{name}" do
        expect(render(source)).to eq(html)
      end
    end

    it 'renders nested tags and escapes output' do
      source = "%ul\n  - items.each do |item|\n    %li.row{title: item}= item"

      expect(render(source, items: ['<&'])).to eq("<ul>\n<li class=\"row\" title=\"&lt;&amp;\">&lt;&amp;</li>\n</ul>\n")
    end

    it 'renders interpolated text' do
      expect(render('%p Hello #{name}', name: '<Ruby>')).to eq("<p>Hello &lt;Ruby&gt;</p>\n")
    end

    it 'preserves whitespace control across branches' do
      expect(render("- if true\n  a\n- else\n  b\n%br>\nc")).to eq("a<br>c\n")
    end

    it 'suppresses the newline after interpolation inside a compact tag' do
      source = "%div<\n  hello\n  \#{name}!\n  world"

      expect(render(source, name: 'Ruby')).to eq("<div>hello\nRuby!world</div>\n")
    end

    it 'renders an HTML5 doctype' do
      expect(render('!!! 5')).to eq("<!DOCTYPE html>\n")
    end
  end

  describe 'escaping' do
    it 'keeps safe HTML outside Rails' do
      expect(render('= html', html: '<b>&</b>'.html_safe)).to eq("<b>&</b>\n")
    end

    it 'does not escape interpolated strings when escape_html is false' do
      expect(Hamli::Template.new(escape_html: false) { '= "<#{value}>"' }.render(Object.new, value: '&')).to eq("<&>\n")
    end
  end

  describe 'blocks and captures' do
    it 'renders only the return value of a helper that yields' do
      expect(render("= 2.times do\n  inside")).to eq('2')
    end

    it 'renders each iteration before the return value when capture is disabled' do
      template = Hamli::Template.new(disable_capture: true) { "= 3.times do |i|\n  = i" }

      expect(template.render).to eq("0\n1\n2\n3")
    end

    it 'returns the captured body to the helper' do
      expect(render("= tapper.call do\n  one\n  = value", tapper: ->(&block) { block.call }, value: 'two')).to eq("one\ntwo\n")
    end

    it 'closes an output block after its rescue and ensure clauses' do
      source = "= 1.times do\n  - raise 'error'\n- rescue\n  recovered\n- ensure\n  done\n%p after"

      expect(render(source)).to eq("1<p>after</p>\n")
    end

    it 'separates the buffers of nested output blocks' do
      wrap = ->(&block) { "[#{block.call}]" }
      source = "!= wrap.call do\n  a\n  != wrap.call do\n    b\n  c"

      expect(render(source, wrap:)).to eq("[a\n[b\n]c\n]")
    end
  end

  describe 'comments and branches' do
    it 'joins if and else across a Haml comment' do
      source = "- if ok\n  yes\n-# note\n- else\n  no"

      expect(render(source, ok: true)).to eq("yes\n")
      expect(render(source, ok: false)).to eq("no\n")
    end

    it 'keeps multiline Haml comments in the tree when compiling adjacent branches' do
      source = "- if ok\n  yes\n-# note\n  hidden\n-# more\n- else\n  no"
      result = described_class.parse(source)
      allow(described_class).to receive(:parse).with(source).and_return(result)

      described_class.compile(source)

      expect(result.document.body[1]).to be_a(Hamli::HamlCommentNode).and have_attributes(location: have_attributes(slice: "-# note\n  hidden", start_line: 3, end_line: 4))
    end

    it 'skips consecutive and multiline Haml comments between branches' do
      source = "- if ok\n  yes\n-# note\n  hidden\n-# more\n- else\n  no"

      expect(render(source, ok: true)).to eq("yes\n")
      expect(render(source, ok: false)).to eq("no\n")
    end

    it 'joins nested when branches across Haml comments' do
      source = "- case value\n  - when 1\n    one\n  -# note\n  - when 2\n    two\n  -# fallback\n  - else\n    other"

      expect(render(source, value: 1)).to eq("one\n")
      expect(render(source, value: 2)).to eq("two\n")
      expect(render(source, value: 3)).to eq("other\n")
    end

    it 'renders HTML comments and does not join branches across them' do
      expect(render("- if false\n  yes\n/ note")).to eq("<!-- note -->\n")
      expect { render("- if false\n  yes\n/ note\n- else\n  no") }.to raise_error(SyntaxError)
    end

    it 'reports the HTML comment between nested when branches' do
      source = "- case 1\n  - when 1\n    one\n  / note\n  - when 2\n    two"

      expect { render(source) }.to raise_error(Hamli::UnsupportedFeatureError) do |error|
        expect(error.line).to eq(4)
      end
    end

    it 'interpolates HTML comments and escapes values' do
      expect(render('/ 日本語 #{name} \#{name}', name: '<&')).to eq("<!-- 日本語 &lt;&amp; \#{name} -->\n")
    end

    it 'reports content nested under an inline HTML comment' do
      expect { render("/ note\n\n  %p text") }.to raise_error(ArgumentError, /Line 3: unexpected indentation/)
    end
  end

  describe 'line continuations' do
    it 'joins pipe-terminated text and preserves the space before the final pipe' do
      expect(render("a |\n  b |\nc")).to eq("a b \nc\n")
    end

    it 'joins interpolated text across blank lines without losing escaping' do
      expect(render("a |  \r\n\r\n  \#{value} |", value: '<')).to eq("a &lt; \n")
    end

    it 'joins hash attributes without rendering the closing pipe as content' do
      expect(render("%input{ |\n  type: \"checkbox\" |\n} |\n%hr")).to eq("<input type=\"checkbox\">\n<hr>\n")
    end

    it 'keeps Ruby operators and block parameters in ordinary multiline attributes' do
      source = "%p{title: [1].map { |x |\n  x |\n  2 }.first || 0}"

      expect(render(source)).to eq("<p title=\"3\"></p>\n")
    end

    it 'joins arguments inside a text interpolation' do
      expect(render("x = \#{ \"a\". |\n  slice(0, |\n  1) } |")).to eq("x = a \n")
    end

    it 'joins a method call without evaluating a pipe operator' do
      expect(render("x = \#{ \"a\". |\n  upcase } |")).to eq("x = A \n")
    end

    it 'strips trailing whitespace from joined inline text' do
      expect(render("%p a |\n  b |")).to eq("<p>a b</p>\n")
    end

    it 'leaves literal pipes and Ruby block parameters intact' do
      expect(render("a|\n- [1].each do |x |\n  = x")).to eq("a|\n1\n")
    end

    it 'evaluates pipe-terminated Ruby separately from the next text line' do
      expect(render("= 'a' +  |\n  'b' + |\n  'c' |\n'd'")).to eq("abc\n'd'\n")
    end

    it 'keeps line numbers after multiline attributes in a branch' do
      source = "- if true\n  %p{a: 1 + 1,\n    b: 2 + 2}\n  = __LINE__"

      expect(render(source)).to eq(%(<p a="2" b="4"></p>\n4\n))
    end

    it 'reports the opening brace of unclosed hash attributes' do
      expect { render("%div\n  %p{title: 'x'") }.to raise_error(ArgumentError, /Line 2: unclosed attribute hash/)
    end
  end

  describe 'locals and buffers' do
    it 'keeps template locals intact' do
      source = "- _hamli_attribute_0 = 'en'\n%a{title: name, lang: _hamli_attribute_0}\n= _hamli_attribute_0"

      expect(render(source, name: 'x')).to eq(%(<a lang="en" title="x"></a>\nen\n))
    end

    it 'avoids collisions with the output buffer and template locals' do
      source = "- __hamli_attribute_0 = 'ok'\n%p{title: name, lang: language}\n= __hamli_attribute_0"
      template = Hamli::Template.new(buffer: '_hamli_attribute_0') { source }

      expect(template.render(Object.new, name: 'n', language: 'en')).to eq(
        %(<p lang="en" title="n"></p>\nok\n)
      )
    end
  end
end
