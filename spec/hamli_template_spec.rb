# frozen_string_literal: true

require 'active_support/core_ext/string/output_safety'
require 'haml'
require 'hamli/tilt'
require 'tempfile'

RSpec.describe Hamli do
  def render(source, **locals)
    Hamli::Template.new { source }.render(Object.new, locals)
  end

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

  it 'keeps extra indentation in a second JavaScript filter inside a template literal' do
    source = ":javascript\n void 0;\n:javascript\n   const text = `a\n   b`;"

    expect(render(source)).to eq("<script>\n  void 0;\n</script>\n<script>\n    const text = `a\n    b`;\n</script>\n")
  end

  it 'removes the enclosing tag and filter indentation from nested JavaScript' do
    source = "%div\n  :javascript\n    if (ok) {\n      run();\n    }"

    expect(render(source)).to eq("<div>\n<script>\n  if (ok) {\n    run();\n  }\n</script>\n</div>\n")
  end

  it 'renders a multiline JavaScript interpolation' do
    source = ":javascript\n  x = \#{[1,\n    2].size};\n"

    expect(render(source)).to eq("<script>\n  x = 2;\n</script>\n")
  end

  it 'keeps indentation and blank lines around multiline interpolations with CRLF' do
    source = ":javascript\r\n  if (ok) {\r\n    log(\"名前\", \#{[1,\r\n      2].size}, \#{3});\r\n\r\n  }"

    expect(render(source)).to eq("<script>\n  if (ok) {\n    log(\"名前\", 2, 3);\n  \n  }\n</script>\n")
  end

  it 'escapes both literals and multiline expressions in an escaped filter' do
    source = ":escaped\n  <\#{[1,\n    2].join('&')}>"

    expect(render(source)).to eq("&lt;1&amp;2&gt;\n")
  end

  it 'interpolates only the unescaped occurrence of the same expression' do
    source = <<~'HAML'
      :plain
        \#{1} #{1}
    HAML

    expect(render(source)).to eq("\#{1} 1\n\n")
  end

  it 'renders nested tags and escapes output' do
    source = "%ul\n  - items.each do |item|\n    %li.row{title: item}= item"

    expect(render(source, items: ['<&'])).to eq("<ul>\n<li class=\"row\" title=\"&lt;&amp;\">&lt;&amp;</li>\n</ul>\n")
  end

  [
    "%p(z=first\n  a=missing)",
    "%p{z: first,\n  a: missing}",
    "%p(z=first\n  a=second){b: missing}",
    "%p(z='one'\n  a=\"prefix\#{missing}\")",
    ".card(class=first\n  title=missing)"
  ].each do |source|
    it "reports the failing attribute line in #{source.inspect}" do
      template = Hamli::Template.new('example.haml', 1) { source }

      expect { template.render(Object.new, first: 1, second: 2) }.to raise_error(NameError, /missing/) do |error|
        expect(error.backtrace_locations.first.lineno).to eq(2)
      end
    end
  end

  it 'evaluates multiline attributes in source order before sorting the output' do
    values = ['<one>', 'two']
    scope = Object.new
    scope.define_singleton_method(:item) { values.shift }
    source = "%p(z=item\n  a=item\n  b=__LINE__)\n= __LINE__"

    expect(Hamli::Template.new { source }.render(scope)).to eq(%(<p a="two" b="3" z="&lt;one&gt;"></p>\n4\n))
  end

  it 'removes only the final newline inside pre and textarea in unescaped preserve output' do
    html = "<pre>\n  a\n\n</pre>\n<textarea rows=\"2\">b\r\n  c\r\n</textarea>"

    expect(render('!~ html', html:)).to eq(%(<pre>&#x000A;  a&#x000A;</pre>\n<textarea rows="2">b&#x000A;  c</textarea>\n))
  end

  it 'preserves evaluation order while sorting attributes' do
    calls = []
    source = '%a{title: (calls << 1; "one"), data: {z: (calls << 2; "two"), post_id: (calls << 3; "three")}}'

    expect(render(source, calls:)).to eq(%(<a data-post-id="three" data-z="two" title="one"></a>\n))
    expect(calls).to eq([1, 2, 3])
  end

  it 'discards an opening tag when the first attribute raises after begin' do
    expect(render("- begin\n  %i{title: raise}\n- rescue\n  ok")).to eq("ok\n")
  end

  it 'keeps nested attributes before individual attributes with the same prefix' do
    source = "%a{data: {z: 1}, 'data-a': 2, aria: {z: 3}, 'aria-a': 4}"

    expect(described_class.compile(source)).not_to include('AttributeRenderer')
    expect(render(source)).to eq(%(<a aria-z="3" aria-a="4" data-z="1" data-a="2"></a>\n))
  end

  it 'merges HTML attributes before hash attributes in either source order' do
    hash = "{a: 3, class: 'a', id: 'a'}"
    html = "(a='1' class='b' id='b')"
    expected = %(<p a="3" class="b a" id="b_a"></p>\n)

    expect(render("%p#{hash}#{html}")).to eq(expected)
    expect(render("%p#{html}#{hash}")).to eq(expected)
  end

  it 'merges dynamic attributes between shorthand and object references' do
    object = stub_const('Record', Struct.new(:id)).new(4)
    source = '%p.c#d{a: x, class: x, id: x}(a=y class=y id=y)[object]'

    expect(render(source, object:, x: 'a', y: 'b')).to eq(%(<p a="a" class="c b a record" id="d_b_a_record_4"></p>\n))
  end

  it 'evaluates hash and HTML values once in source order before merging' do
    values = %w[a b]

    expect(render('%p{class: values.shift}(class="#{values.shift}")', values:)).to eq(%(<p class="b a"></p>\n))
    expect(values).to be_empty
  end

  it 'evaluates mixed attributes once in source order and escapes both values' do
    calls = []
    source = %q(%a{'data-a': (calls << 1; '<&'), data: {z: (calls << 2; '"&')}})

    expect(render(source, calls:)).to eq(%(<a data-z="&quot;&amp;" data-a="&lt;&amp;"></a>\n))
    expect(calls).to eq([1, 2])
  end

  it 'retains both values when a nested attribute has the same name as an individual one' do
    expect(render("%a{'aria-a': 2, aria: {a: 1}}")).to eq(%(<a aria-a="1" aria-a="2"></a>\n))
  end

  it 'compiles literal hash attributes into one static string' do
    source = '%input{width: 0x10, disabled: true, checked: false, title: nil, type: :submit}'

    expect(render(source)).to eq(%(<input disabled title="" type="submit" width="16">\n))
    expect(described_class.compile(source)).not_to match(/AttributeRenderer|html_escape|\.then/)
  end

  it 'compiles literal HTML attributes with the same escaping as hash attributes' do
    source = '%input(title="a<&b" disabled width=12)'

    expect(described_class.compile(source)).to eq(described_class.compile('%input{title: "a<&b", disabled: true, width: 12}'))
    expect(render(source)).to eq(%(<input disabled title="a&lt;&amp;b" width="12">\n))
  end

  it 'preserves class and id handling for false and nil' do
    expect(render('%p{class: false, id: nil}')).to eq(%(<p class="" id=""></p>\n))
  end

  it 'omits false boolean attributes and preserves false values on ordinary attributes' do
    source = '%div{custom: false, nomodule: false, pubdate: false, scoped: false, seamless: false, sortable: false, truespeed: false, typemustmatch: false}'

    expect(render(source)).to eq(%(<div custom="false" nomodule="false"></div>\n))
  end

  it 'minimizes true boolean attributes from a dynamic hash' do
    attributes = %i[custom nomodule pubdate scoped seamless sortable truespeed typemustmatch].to_h { |name| [name, true] }

    expect(render('%div{attributes}', attributes: attributes)).to eq(%(<div custom="true" nomodule="true" pubdate scoped seamless sortable truespeed typemustmatch></div>\n))
  end

  it 'uses the configured format for literal booleans' do
    template = Hamli::Template.new(format: :xhtml) { '%input(disabled)' }

    expect(template.render).to eq(%(<input disabled="disabled" />\n))
  end

  it 'evaluates dynamic values once in source order among literals' do
    calls = []
    source = '%a{title: (calls << 1; "one"), tabindex: 0, href: (calls << 2; "two")}'

    expect(render(source, calls:)).to eq(%(<a href="two" tabindex="0" title="one"></a>\n))
    expect(calls).to eq([1, 2])
  end

  it 'keeps interpolated HTML attributes dynamic' do
    expect(render('%p(title="Hi #{name}")', name: '<&')).to eq(%(<p title="Hi &lt;&amp;"></p>\n))
  end

  it 'interpolates single-quoted HTML attributes but preserves single-quoted Ruby strings' do
    source = %q(%a(title='Hi #{name}'){alt: 'Hi #{name}'})

    expect(render(source, name: 'Alice')).to eq(%(<a alt="Hi \#{name}" title="Hi Alice"></a>\n))
  end

  it 'distinguishes escaped interpolation from a literal backslash before an expression' do
    source = <<~'HAML'
      %a(title='あ "Hi" it\'s \#{name} \\#{name} &')
    HAML

    expect(render(source, name: '<')).to eq(%(<a title="あ &quot;Hi&quot; it&#39;s \#{name} \\&lt; &amp;"></a>\n))
  end

  it 'evaluates each expression once in order when merging dynamic attributes' do
    calls = []
    source = %q(%a(title='#{tick.call(1)} #{tick.call(2)}'){**attrs})
    tick = ->(value) { (calls << value).last }

    expect(render_rails(source, attrs: {}, tick:)).to eq(%(<a title="1 2"></a>\n))
    expect(calls).to eq([1, 2])
  end

  it 'keeps template locals intact' do
    source = "- _hamli_attribute_0 = 'en'\n%a{title: name, lang: _hamli_attribute_0}\n= _hamli_attribute_0"

    expect(render(source, name: 'x')).to eq(%(<a lang="en" title="x"></a>\nen\n))
  end

  it 'keeps array values intact for multiple attributes' do
    source = '%p{title: name, id: identifier, class: classes}'

    expect(render(source, name: '<&', identifier: %w[a b], classes: %w[c d])).to eq(
      %(<p class="c d" id="a_b" title="&lt;&amp;"></p>\n)
    )
  end

  it 'avoids collisions with the output buffer and template locals' do
    source = "- __hamli_attribute_0 = 'ok'\n%p{title: name, lang: language}\n= __hamli_attribute_0"
    template = Hamli::Template.new(buffer: '_hamli_attribute_0') { source }

    expect(template.render(Object.new, name: 'n', language: 'en')).to eq(
      %(<p lang="en" title="n"></p>\nok\n)
    )
  end

  it 'evaluates dynamic boolean attributes once before sorting and escaping them' do
    values = [false, '<&"', nil, true]
    source = '%input{disabled: values.shift, checked: values.shift, hidden: values.shift, autofocus: values.shift}'

    expect(render(source, values:)).to eq(%(<input autofocus checked="&lt;&amp;&quot;">\n))
    expect(values).to be_empty
  end

  it 'expands a single dynamic boolean in XHTML' do
    template = Hamli::Template.new(format: :xhtml, attr_quote: "'") { '%input{checked: values.shift}' }
    values = [true, false]

    expect(template.render(Object.new, values:)).to eq("<input checked='checked' />\n")
    expect(values).to eq([false])
  end

  it 'does not duplicate a literal id when nested data names overlap' do
    expect(render("%p{id: 'k', data: {a: value, a_b: 1}}", value: 'x')).to eq(%(<p data-a="x" data-a-b="1" id="k"></p>\n))
  end

  it 'merges shorthand classes and ids with multiple hash attributes in source evaluation order' do
    values = %w[title wide item]
    source = '.card#top{title: values.shift, class: values.shift, id: values.shift}'

    expect(render(source, values:)).to eq(%(<div class="card wide" id="top_item" title="title"></div>\n))
  end

  it 'merges literal classes and ids into shorthand attributes' do
    expect(described_class.compile(".card#top{class: ['wide', nil], id: nil}")).to include('<div class=\"card wide\" id=\"top\"></div>')
  end

  it 'evaluates nested data before merging and escaping shorthand classes' do
    values = ['<&', 'odd&']
    source = '%li.row{data: {item_id: values.shift}, class: values.shift}'

    expect(render(source, values:)).to eq(%(<li class="row odd&amp;" data-item-id="&lt;&amp;"></li>\n))
    expect(values).to be_empty
  end

  it 'deduplicates shorthand classes and splits computed class lists' do
    expect(render('.row{class: value}', value: 'row')).to eq(%(<div class="row"></div>\n))
    expect(render('.row{class: value}', value: ['a row', nil, ['b a']])).to eq(%(<div class="row a b"></div>\n))
  end

  it 'merges shorthand and computed attributes' do
    expect(render('.box{props}', props: { class: %w[box large] })).to eq(%(<div class="box large"></div>\n))
  end

  it 'handles recursive data attributes' do
    data = { item_id: 42 }
    data[:self] = data

    expect(render('%p{data: data}', data:)).to eq(%(<p data-item-id="42"></p>\n))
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

  it 'removes indentation from continued attribute strings' do
    source = "%div{title: \"hello\n  world \#{name}\"}"

    expect(render(source, name: '<&')).to eq(%(<div title="hello\nworld &lt;&amp;"></div>\n))
  end

  it 'interpolates HTML comments and escapes values' do
    expect(render('/ 日本語 #{name} \#{name}', name: '<&')).to eq("<!-- 日本語 &lt;&amp; \#{name} -->\n")
  end

  it 'supports attribute names starting with a hash' do
    expect(render('%p(#foo=name)', name: '<&')).to eq(%(<p #foo="&lt;&amp;"></p>\n))
  end

  it 'rejects unsafe attribute names even after a hash' do
    expect { render('%p{attributes}', attributes: { '#foo bar' => 'x' }) }.to raise_error(ArgumentError)
  end

  it 'escapes html_safe values in dynamic attribute hashes' do
    expect(render('%p{attributes}', attributes: { title: '<"&'.html_safe })).to eq(%(<p title="&lt;&quot;&amp;"></p>\n))
  end

  it 'escapes html_safe values interpolated into attributes' do
    expect(render('%p(title="a#{value}b")', value: '<"&'.html_safe)).to eq(%(<p title="a&lt;&quot;&amp;b"></p>\n))
  end

  it 'escapes html_safe elements of class arrays' do
    expect(render('%p{class: [value]}', value: '<"&'.html_safe)).to eq(%(<p class="&lt;&quot;&amp;"></p>\n))
  end

  it 'escapes html_safe values in nested data attributes' do
    expect(render('%p{data: { value: value }}', value: '<"&'.html_safe)).to eq(%(<p data-value="&lt;&quot;&amp;"></p>\n))
  end

  ['foo bar', 'foo"bar', "foo'bar", 'foo=bar', 'foo/bar'].each do |name|
    it "rejects the dynamic attribute name #{name.inspect}" do
      expect { render('%p{attributes}', attributes: { name => 'x' }) }.to raise_error(ArgumentError, 'Invalid attribute name')
    end

    %w[aria data].each do |prefix|
      it "rejects the nested #{prefix} attribute name #{name.inspect}" do
        expect { render("%p{#{prefix}: attributes}", attributes: { name => 'x' }) }
          .to raise_error(ArgumentError, 'Invalid attribute name')
      end
    end
  end

  it 'rejects invalid indentation' do
    expect { described_class.compile('  %a') }.to raise_error(ArgumentError, /Line 1/)
  end

  it 'reports the offending attribute on the continuation line' do
    source = "%p(foo='bar'\r\n日本 'bad')"
    expect { described_class.compile(source) }.to raise_error(Hamli::TemplateError) do |error|
      expect(error.line).to eq(2)
      expect(error.message).to include('invalid attribute list')
    end
  end

  it 'points to the missing value after a multiline attribute name' do
    result = described_class.parse("%p(foo='bar'\n  baz=)")

    expect(result.errors.first.location.start_line).to eq(2)
    expect(result.errors.first.location.start_character_column).to eq(6)
  end

  it 'reports the opening brace of unclosed hash attributes' do
    expect { render("%div\n  %p{title: 'x'") }.to raise_error(ArgumentError, /Line 2: unclosed attribute hash/)
  end

  it 'reports the line containing an invalid UTF-8 byte' do
    expect { described_class.compile("foo\r\nbar\r\nb\xFEaz".b) }.to raise_error(ArgumentError, /Line 3: invalid UTF-8/)
  end

  it 'reports content nested under an inline HTML comment' do
    expect { render("/ note\n\n  %p text") }.to raise_error(ArgumentError, /Line 3: unexpected indentation/)
  end

  it 'rejects nil attribute groups' do
    expect { render('%div{attributes}', attributes: nil) }.to raise_error(ArgumentError, /attributes/)
  end

  it 'restores a custom Tilt buffer when rendering fails' do
    scope = Object.new
    scope.instance_variable_set(:@buffer, 'original')
    template = Hamli::Template.new(outvar: '@buffer') { "- raise 'failed'" }

    expect { template.render(scope) }.to raise_error(RuntimeError, 'failed')
    expect(scope.instance_variable_get(:@buffer)).to eq('original')
  end

  it 'escapes interpolated safe HTML when use_html_safe is false' do
    template = Hamli::Template.new(use_html_safe: false) { '%p hello #{name}' }

    expect(template.render(Object.new, name: '<b>'.html_safe)).to eq("<p>hello &lt;b&gt;</p>\n")
  end

  def render_rails(source, **locals)
    buffer = +''
    buffer.define_singleton_method(:safe_concat) { |value| self << value }
    expect(Hamli::Template.new(rails: true) { source }.render(Object.new, output_buffer: buffer, **locals)).to be(buffer)
    buffer
  end

  it 'writes escaped text to the Rails output buffer' do
    expect(render_rails('%p= name', name: '<&')).to eq("<p>&lt;&amp;</p>\n")
  end

  it 'preserves safe HTML in Rails string interpolation' do
    expect(render_rails('%p= "#{html}"', html: '<b>&amp;</b>'.html_safe)).to eq("<p><b>&amp;</b></p>\n")
  end

  it 'escapes plain text alongside safe HTML in Rails string interpolation' do
    source = '%p= "<#{html.to_s} & #{text}>"'

    expect(render_rails(source, html: '<b>&amp;</b>'.html_safe, text: '<&')).to eq("<p>&lt;<b>&amp;</b> &amp; &lt;&amp;&gt;</p>\n")
  end

  it 'preserves safe HTML in nested Rails interpolation' do
    expect(render_rails('#{"#{html}"}', html: '&lt;'.html_safe)).to eq("&lt;\n")
  end

  it 'escapes literal and plain text alongside safe HTML in nested Rails interpolation' do
    source = '%p #{"<#{html}#{text}"}'

    expect(render_rails(source, html: '&lt;'.html_safe, text: '&lt;')).to eq("<p>&lt;&lt;&amp;lt;</p>\n")
  end

  it 'renders an HTML5 doctype' do
    expect(render('!!! 5')).to eq("<!DOCTYPE html>\n")
  end

  it 'supports the Tilt extension' do
    expect(Tilt['hamli']).to eq(Hamli::Template)
  end

  it 'includes the Tilt template filename and line in a syntax error' do
    file = Tempfile.new(['bad', '.hamli']).tap { |tempfile| tempfile.write("%div\n  %p\n %b") && tempfile.close }
    expect { Hamli::Template.new(file.path) }.to raise_error(Hamli::TemplateError, "#{file.path}:3: unexpected indentation") do |error|
      expect(error).to have_attributes(filename: file.path, line: 3, location: have_attributes(start_line: 3))
    end
  end

  it 'includes an explicit Tilt filename in a syntax error' do
    expect { Hamli::Template.new(filename: 'app/views/pages/show.html.hamli') { '  %a' } }
      .to raise_error(Hamli::TemplateError, 'app/views/pages/show.html.hamli:1: unexpected indentation')
  end

  it 'keeps the previous Tilt syntax error message without a filename' do
    expect { Hamli::Template.new { '  %a' } }
      .to raise_error(Hamli::TemplateError, 'Line 1: unexpected indentation')
  end

  it 'provides the preserve helper through Tilt' do
    source = "= preserve(text)\n!= preserve(text)"
    text = "<b>a & b</b>\nsecond\r\nthird\n\n"
    expected = Haml::Template.new { source.dup }.render(Object.new, text:)

    expect(render(source, text:)).to eq(expected)
  end

  it 'does not override a preserve helper defined by the scope' do
    scope = Class.new { def preserve(_input) = 'user-defined' }.new
    expect(Hamli::Template.new { '= preserve("a\nb")' }.render(scope)).to eq("user-defined\n")
  end

  it 'renders a plain template in a frozen scope' do
    expect(Hamli::Template.new { '%p hi' }.render(Object.new.freeze)).to eq("<p>hi</p>\n")
  end

  it 'respects explicit interpolation escaping regardless of the default' do
    source = "%p!== \#{name}\n%p&== \#{name}"
    template = Hamli::Template.new(escape_html: false) { source }

    expect(template.render(Object.new, name: '<&')).to eq("<p><&</p>\n<p>&lt;&amp;</p>\n")
  end

  it 'renders an empty plain filter as a newline' do
    expect(render(':plain')).to eq("\n")
  end

  it 'keeps the newline before a multiline expression after an empty plain filter' do
    expect(render(<<~HAML)).to eq("\nBar\n")
      :plain
      = { :a => "Bar",      |
          :b => "Baz" }[:a] |
    HAML
  end

  it 'keeps a blank line between preformatted lines around an empty plain filter' do
    expect(render("%pre\n  Foo\n  :plain\n  Bar")).to eq("<pre>Foo\n\nBar</pre>\n")
  end

  it 'keeps source lines across a Ruby filter' do
    expect(render(":ruby\n  line = __LINE__\n= line\n= __LINE__")).to eq("2\n4\n")
  end

  it 'reports invalid nesting once and keeps parsing siblings' do
    source = "%p= 1\n  %b hi\n  %i bye\n%hr"
    result = described_class.parse(source)

    expect(result.errors.size).to eq(1)
    expect(result.errors.first.location.slice).to eq('1')
    expect(result.document.body.last.name).to eq('hr')
  end

  it 'raises a template error for invalid nesting' do
    expect { described_class.compile("%p= 1\n  %b hi") }.to raise_error(Hamli::TemplateError, /Line 1: cannot nest/)
  end

  it 'rejects nesting even when a complete expression contains the word do' do
    expect(described_class.parse("= 'do'\n  child")).not_to be_success
  end

  it 'accepts an output block with parameters' do
    expect(described_class.parse("= helper do |item|\n  = item")).to be_success
  end

  it 'distinguishes an unknown filter from a syntax error' do
    source = "%div\n  :custom\n    hi"

    expect(described_class.parse(source)).to be_success
    expect(Hamli::UnsupportedFeatureError.superclass).to eq(StandardError)
  end

  it 'locates the unknown filter' do
    source = "%div\n  :custom\n    hi"

    expect { described_class.compile(source) }.to raise_error(Hamli::UnsupportedFeatureError, 'Line 2: unsupported filter custom') do |error|
      expect(error.line).to eq(2)
      expect(error.location.start_character_column).to eq(2)
    end
  end

  %w[!~ &~ ~].each do |operator|
    [false, true].each do |escape_html|
      it "renders #{operator} blocks like Haml with escape_html: #{escape_html}" do
        source = "- def self.wrap = yield\n#{operator} wrap do\n  %b x\n  != html"
        html = "<pre>a\nb\n</pre><textarea>c\r\nd\r\n</textarea>"

        expect(Hamli::Template.new(escape_html:) { source }.render(Object.new, html:))
          .to eq(Haml::Template.new(escape_html:) { source }.render(Object.new, html:))
      end
    end

    it "rejects #{operator} blocks on the same line as a tag" do
      expect { described_class.compile("%p#{operator} helper do\n  child") }.to raise_error(Hamli::UnsupportedFeatureError)
    end
  end

  it 'locates unsupported attributes discovered during rendering' do
    source = "%br\n%p{**attrs}"

    expect { render(source, attrs: { title: { foo: 1 } }) }.to raise_error(Hamli::UnsupportedFeatureError) do |error|
      expect(error.location.slice).to eq('{**attrs}')
      expect(error.line).to eq(2)
    end
  end

  it 'includes the filename in an unsupported filter error' do
    expect { described_class.compile("%div\n  :custom\n    hi", filename: 'app/views/pages/show.html.hamli') }
      .to raise_error(Hamli::UnsupportedFeatureError, 'app/views/pages/show.html.hamli:2: unsupported filter custom') do |error|
        expect(error).to have_attributes(filename: 'app/views/pages/show.html.hamli', line: 2, location: have_attributes(start_character_column: 2))
      end
  end

  it 'includes the filename in an unsupported attribute error' do
    template = Hamli::Template.new(filename: 'app/views/pages/show.html.hamli') { "%br\n%p{**attrs}" }
    expect { template.render(Object.new, attrs: { title: { foo: 1 } }) }
      .to raise_error(Hamli::UnsupportedFeatureError, 'app/views/pages/show.html.hamli:2: Nested attributes') do |error|
        expect(error).to have_attributes(filename: 'app/views/pages/show.html.hamli', location: have_attributes(slice: '{**attrs}'))
      end
  end
end
