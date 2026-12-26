# frozen_string_literal: true

require 'active_support/core_ext/string/output_safety'
require 'hamli/attribute_renderer'
require_relative 'support/template_rendering'

RSpec.describe Hamli, '.compile' do
  include TemplateRendering

  describe 'document' do
    it 'rejects non-string sources' do
      expect { described_class.compile(nil) }.to raise_error(ArgumentError, 'Expected template source')
    end

    describe 'locals and buffers' do
      context 'with a local named like an internal variable' do
        let(:haml) do
          <<~HAML.chomp
            - _hamli_attribute_0 = 'en'
            %a{title: name, lang: _hamli_attribute_0}
            = _hamli_attribute_0
          HAML
        end

        let(:html) do
          <<~HTML
            <a lang="en" title="x"></a>
            en
          HTML
        end

        it { expect(render(haml, name: 'x')).to eq(html) }
      end

      it 'avoids collisions with the output buffer and template locals' do
        source = <<~HAML.chomp
          - __hamli_attribute_0 = 'ok'
          %p{title: name, lang: language}
          = __hamli_attribute_0
        HAML
        template = Hamli::Template.new(buffer: '_hamli_attribute_0') { source }

        expect(template.render(Object.new, name: 'n', language: 'en')).to eq(
          %(<p lang="en" title="n"></p>\nok\n)
        )
      end
    end
  end

  describe 'tags' do
    context 'with nested tags and untrusted output' do
      let(:haml) do
        <<~HAML.chomp
          %ul
            - items.each do |item|
              %li.row{title: item}= item
        HAML
      end

      let(:html) do
        <<~HTML
          <ul>
          <li class="row" title="&lt;&amp;">&lt;&amp;</li>
          </ul>
        HTML
      end

      it { expect(render(haml, items: ['<&'])).to eq(html) }
    end

    context 'with whitespace control across branches' do
      let(:haml) do
        <<~HAML.chomp
          - if true
            a
          - else
            b
          %br>
          c
        HAML
      end

      let(:html) do
        <<~HTML
          a<br>c
        HTML
      end

      it { expect(render(haml)).to eq(html) }
    end

    context 'with interpolation inside a compact tag' do
      let(:haml) do
        <<~'HAML'.chomp
          %div<
            hello
            #{name}!
            world
        HAML
      end

      let(:html) do
        <<~HTML
          <div>hello
          Ruby!world</div>
        HTML
      end

      it { expect(render(haml, name: 'Ruby')).to eq(html) }
    end
  end

  describe 'attributes' do
    describe 'attribute names' do
      [
        'bar baz',
        'bar"baz',
        "bar'baz",
        'bar=baz',
        'bar/baz',
        'bar>baz',
        "bar\tbaz",
        ''
      ].each do |name|
        it "rejects an unsafe attribute name #{name.inspect}" do
          source = '%a{ attributes }'

          expect do
            Hamli::Template.new { source }.render(Object.new, { attributes: { name => 'hoge' } })
          end.to raise_error(ArgumentError, 'Invalid attribute name')
        end
      end
    end

    describe 'evaluation order and merging' do
      it 'evaluates multiline attributes in source order before sorting the output' do
        values = ['<one>', 'two']
        scope = Object.new
        scope.define_singleton_method(:item) { values.shift }
        source = <<~HAML.chomp
          %p(z=item
            a=item
            b=__LINE__)
          = __LINE__
        HAML

        expect(Hamli::Template.new { source }.render(scope)).to eq(%(<p a="two" b="3" z="&lt;one&gt;"></p>\n4\n))
      end

      it 'preserves evaluation order while sorting attributes' do
        calls = []
        source = '%a{title: (calls << 1; "one"), data: {z: (calls << 2; "two"), post_id: (calls << 3; "three")}}'

        expect(render(source, calls:)).to eq(%(<a data-post-id="three" data-z="two" title="one"></a>\n))
        expect(calls).to eq([1, 2, 3])
      end

      context 'when the first attribute raises after begin' do
        let(:haml) do
          <<~HAML.chomp
            - begin
              %i{title: raise}
            - rescue
              ok
          HAML
        end

        let(:html) do
          <<~HTML
            ok
          HTML
        end

        it { expect(render(haml)).to eq(html) }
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

      it 'evaluates dynamic values once in source order among literals' do
        calls = []
        source = '%a{title: (calls << 1; "one"), tabindex: 0, href: (calls << 2; "two")}'

        expect(render(source, calls:)).to eq(%(<a href="two" tabindex="0" title="one"></a>\n))
        expect(calls).to eq([1, 2])
      end
    end

    describe 'boolean attributes' do
      context 'with false and nil class and id values' do
        let(:haml) do
          <<~HAML.chomp
            %p{class: false, id: nil}
          HAML
        end

        let(:html) do
          <<~HTML
            <p class="" id=""></p>
          HTML
        end

        it { expect(render(haml)).to eq(html) }
      end

      context 'with false boolean and ordinary attributes' do
        let(:haml) do
          <<~HAML.chomp
            %div{custom: false, nomodule: false, pubdate: false, scoped: false, seamless: false, sortable: false, truespeed: false, typemustmatch: false}
          HAML
        end

        let(:html) do
          <<~HTML
            <div custom="false" nomodule="false"></div>
          HTML
        end

        it { expect(render(haml)).to eq(html) }
      end

      it 'minimizes true boolean attributes from a dynamic hash' do
        attributes = %i[custom nomodule pubdate scoped seamless sortable truespeed typemustmatch].to_h { |name| [name, true] }

        expect(render('%div{attributes}', attributes: attributes)).to eq(%(<div custom="true" nomodule="true" pubdate scoped seamless sortable truespeed typemustmatch></div>\n))
      end

      it 'uses the configured format for literal booleans' do
        template = Hamli::Template.new(format: :xhtml) { '%input(disabled)' }

        expect(template.render).to eq(%(<input disabled="disabled" />\n))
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
    end

    describe 'interpolation and whitespace' do
      context 'with a dynamic HTML attribute' do
        let(:haml) do
          <<~'HAML'.chomp
            %p(title="Hi #{name}")
          HAML
        end

        let(:html) do
          <<~HTML
            <p title="Hi &lt;&amp;"></p>
          HTML
        end

        it { expect(render(haml, name: '<&')).to eq(html) }
      end

      it 'interpolates single-quoted HTML attributes but preserves single-quoted Ruby strings' do
        source = %q(%a(title='Hi #{name}'){alt: 'Hi #{name}'})

        expect(render(source, name: 'Alice')).to eq(%(<a alt="Hi \#{name}" title="Hi Alice"></a>\n))
      end

      context 'with escaped interpolation and literal backslashes' do
        let(:haml) do
          <<~'HAML'
            %a(title='あ "Hi" it\'s \#{name} \\#{name} &')
          HAML
        end

        let(:html) do
          <<~'HTML'
            <a title="あ &quot;Hi&quot; it&#39;s #{name} \&lt; &amp;"></a>
          HTML
        end

        it { expect(render(haml, name: '<')).to eq(html) }
      end

      context 'with a continued attribute string' do
        let(:haml) do
          <<~'HAML'.chomp
            %div{title: "hello
              world #{name}"}
          HAML
        end

        let(:html) do
          <<~HTML
            <div title="hello
            world &lt;&amp;"></div>
          HTML
        end

        it { expect(render(haml, name: '<&')).to eq(html) }
      end
    end

    describe 'classes, ids and data' do
      it 'keeps array values intact for multiple attributes' do
        source = '%p{title: name, id: identifier, class: classes}'

        expect(render(source, name: '<&', identifier: %w[a b], classes: %w[c d])).to eq(
          %(<p class="c d" id="a_b" title="&lt;&amp;"></p>\n)
        )
      end

      it 'does not duplicate a literal id when nested data names overlap' do
        expect(render("%p{id: 'k', data: {a: value, a_b: 1}}", value: 'x')).to eq(%(<p data-a="x" data-a-b="1" id="k"></p>\n))
      end

      it 'merges shorthand classes and ids with multiple hash attributes in source evaluation order' do
        values = %w[title wide item]
        source = '.card#top{title: values.shift, class: values.shift, id: values.shift}'

        expect(render(source, values:)).to eq(%(<div class="card wide" id="top_item" title="title"></div>\n))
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

      context 'with shorthand and computed attributes' do
        let(:haml) do
          <<~HAML.chomp
            .box{props}
          HAML
        end

        let(:html) do
          <<~HTML
            <div class="box large"></div>
          HTML
        end

        it { expect(render(haml, props: { class: %w[box large] })).to eq(html) }
      end

      it 'handles recursive data attributes' do
        data = { item_id: 42 }
        data[:self] = data

        expect(render('%p{data: data}', data:)).to eq(%(<p data-item-id="42"></p>\n))
      end
    end

    describe 'escaping and invalid attributes' do
      context 'with an attribute name starting with a hash' do
        let(:haml) do
          <<~HAML.chomp
            %p(#foo=name)
          HAML
        end

        let(:html) do
          <<~HTML
            <p #foo="&lt;&amp;"></p>
          HTML
        end

        it { expect(render(haml, name: '<&')).to eq(html) }
      end

      it 'rejects unsafe attribute names even after a hash' do
        expect { render('%p{attributes}', attributes: { '#foo bar' => 'x' }) }.to raise_error(ArgumentError)
      end

      context 'with safe HTML in a dynamic attribute hash' do
        let(:haml) do
          <<~HAML.chomp
            %p{attributes}
          HAML
        end

        let(:html) do
          <<~HTML
            <p title="&lt;&quot;&amp;"></p>
          HTML
        end

        it { expect(render(haml, attributes: { title: '<"&'.html_safe })).to eq(html) }
      end

      context 'with safe HTML interpolated into an attribute' do
        let(:haml) do
          <<~'HAML'.chomp
            %p(title="a#{value}b")
          HAML
        end

        let(:html) do
          <<~HTML
            <p title="a&lt;&quot;&amp;b"></p>
          HTML
        end

        it { expect(render(haml, value: '<"&'.html_safe)).to eq(html) }
      end

      context 'with safe HTML in a class array' do
        let(:haml) do
          <<~HAML.chomp
            %p{class: [value]}
          HAML
        end

        let(:html) do
          <<~HTML
            <p class="&lt;&quot;&amp;"></p>
          HTML
        end

        it { expect(render(haml, value: '<"&'.html_safe)).to eq(html) }
      end

      context 'with safe HTML in a nested data attribute' do
        let(:haml) do
          <<~HAML.chomp
            %p{data: { value: value }}
          HAML
        end

        let(:html) do
          <<~HTML
            <p data-value="&lt;&quot;&amp;"></p>
          HTML
        end

        it { expect(render(haml, value: '<"&'.html_safe)).to eq(html) }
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

      it 'rejects nil attribute groups' do
        expect { render('%div{attributes}', attributes: nil) }.to raise_error(ArgumentError, /attributes/)
      end

      it 'locates unsupported attributes discovered during rendering' do
        source = <<~HAML.chomp
          %br
          %p{**attrs}
        HAML

        expect { render(source, attrs: { title: { foo: 1 } }) }.to raise_error(Hamli::UnsupportedFeatureError) do |error|
          expect(error.location.slice).to eq('{**attrs}')
          expect(error.line).to eq(2)
        end
      end
    end
  end

  describe 'output' do
    describe 'escaping' do
      context 'with safe HTML outside Rails' do
        let(:haml) do
          <<~HAML.chomp
            = html
          HAML
        end

        let(:html) do
          <<~HTML
            <b>&</b>
          HTML
        end

        it { expect(render(haml, html: '<b>&</b>'.html_safe)).to eq(html) }
      end

      it 'does not escape interpolated strings when escape_html is false' do
        expect(Hamli::Template.new(escape_html: false) { '= "<#{value}>"' }.render(Object.new, value: '&')).to eq("<&>\n")
      end
    end

    describe 'blocks and captures' do
      context 'when a yielding helper returns a number' do
        let(:haml) do
          <<~HAML.chomp
            = 2.times do
              inside
          HAML
        end

        let(:html) do
          <<~HTML.chomp
            2
          HTML
        end

        it { expect(render(haml)).to eq(html) }
      end

      it 'renders each iteration before the return value when capture is disabled' do
        template = Hamli::Template.new(disable_capture: true) { "= 3.times do |i|\n  = i" }

        expect(template.render).to eq("0\n1\n2\n3")
      end

      context 'when a helper returns its captured body' do
        let(:haml) do
          <<~HAML.chomp
            = tapper.call do
              one
              = value
          HAML
        end

        let(:html) do
          <<~HTML
            one
            two
          HTML
        end

        it { expect(render(haml, tapper: ->(&block) { block.call }, value: 'two')).to eq(html) }
      end

      context 'with rescue and ensure inside an output block' do
        let(:haml) do
          <<~HAML.chomp
            = 1.times do
              - raise 'error'
            - rescue
              recovered
            - ensure
              done
            %p after
          HAML
        end

        let(:html) do
          <<~HTML
            1<p>after</p>
          HTML
        end

        it { expect(render(haml)).to eq(html) }
      end

      it 'separates the buffers of nested output blocks' do
        wrap = ->(&block) { "[#{block.call}]" }
        source = <<~HAML.chomp
          != wrap.call do
            a
            != wrap.call do
              b
            c
        HAML

        expect(render(source, wrap:)).to eq("[a\n[b\n]c\n]")
      end
    end

    describe 'preserved whitespace' do
      it 'leaves code untouched in the ~ operator while find_and_preserve converts it' do
        html = "<code>a\nb</code>"
        template = Hamli::Template.new { '!~ html' }

        expect(template.render(Object.new, html:)).to eq("<code>a\nb</code>\n")
        expect(Hamli::Preserver.find_and_preserve(html, Hamli::Preserver::DEFAULT_TAGS))
          .to eq('<code>a&#x000A;b</code>')
      end

      it 'removes only the final newline inside pre and textarea in unescaped preserve output' do
        html = "<pre>\n  a\n\n</pre>\n<textarea rows=\"2\">b\r\n  c\r\n</textarea>"

        expect(render('!~ html', html:)).to eq(%(<pre>&#x000A;  a&#x000A;</pre>\n<textarea rows="2">b&#x000A;  c</textarea>\n))
      end

      %w[!~ &~ ~].each do |operator|
        it "rejects #{operator} blocks on the same line as a tag" do
          expect { described_class.compile("%p#{operator} helper do\n  child") }.to raise_error(Hamli::UnsupportedFeatureError)
        end
      end
    end
  end

  describe 'control flow' do
    context 'with a trimmed tag at the start of a branch' do
      let(:haml) do
        <<~HAML.chomp
          a
          - if true
            %b> c
        HAML
      end

      let(:html) do
        <<~HTML.chomp
          a<b>c</b>
        HTML
      end

      it { expect(render(haml)).to eq(html) }
    end

    context 'with an empty else' do
      let(:haml) do
        <<~HAML.chomp
          - if false
            a
          - else
          b
        HAML
      end

      let(:html) do
        <<~HTML
          b
        HTML
      end

      it { expect(render(haml)).to eq(html) }
    end
  end

  describe 'HTML comments' do
    context 'with a conditional comment' do
      let(:haml) do
        <<~HAML.chomp
          /[if IE]
            %p a
          b
        HAML
      end

      let(:html) do
        <<~HTML
          <!--[if IE]>
          <p>a</p>
          <![endif]-->
          b
        HTML
      end

      it { expect(render(haml)).to eq(html) }
    end

    it 'renders HTML comments and does not join branches across them' do
      source = <<~HAML.chomp
        - if false
          yes
        / note
      HAML

      expect(render(source)).to eq("<!-- note -->\n")
      expect { render(<<~HAML.chomp) }.to raise_error(SyntaxError)
        - if false
          yes
        / note
        - else
          no
      HAML
    end

    it 'reports the HTML comment between nested when branches' do
      source = <<~HAML.chomp
        - case 1
          - when 1
            one
          / note
          - when 2
            two
      HAML

      expect { render(source) }.to raise_error(Hamli::UnsupportedFeatureError) do |error|
        expect(error.line).to eq(4)
      end
    end

    context 'with interpolation in an HTML comment' do
      let(:haml) do
        <<~'HAML'.chomp
          / 日本語 #{name} \#{name}
        HAML
      end

      let(:html) do
        <<~'HTML'
          <!-- 日本語 &lt;&amp; #{name} -->
        HTML
      end

      it { expect(render(haml, name: '<&')).to eq(html) }
    end

    it 'reports content nested under an inline HTML comment' do
      expect { render(<<~HAML.chomp) }.to raise_error(ArgumentError, /Line 3: unexpected indentation/)
        / note

          %p text
      HAML
    end
  end

  describe 'Haml comments' do
    it 'joins if and else across a Haml comment' do
      source = <<~HAML.chomp
        - if ok
          yes
        -# note
        - else
          no
      HAML

      expect(render(source, ok: true)).to eq("yes\n")
      expect(render(source, ok: false)).to eq("no\n")
    end

    it 'keeps multiline Haml comments in the tree when compiling adjacent branches' do
      source = <<~HAML.chomp
        - if ok
          yes
        -# note
          hidden
        -# more
        - else
          no
      HAML
      result = described_class.parse(source)
      allow(described_class).to receive(:parse).with(source).and_return(result)

      described_class.compile(source)

      expect(result.document.body[1]).to be_a(Hamli::HamlCommentNode).and have_attributes(location: have_attributes(slice: "-# note\n  hidden", start_line: 3, end_line: 4))
    end

    it 'skips consecutive and multiline Haml comments between branches' do
      source = <<~HAML.chomp
        - if ok
          yes
        -# note
          hidden
        -# more
        - else
          no
      HAML

      expect(render(source, ok: true)).to eq("yes\n")
      expect(render(source, ok: false)).to eq("no\n")
    end

    it 'joins nested when branches across Haml comments' do
      source = <<~HAML.chomp
        - case value
          - when 1
            one
          -# note
          - when 2
            two
          -# fallback
          - else
            other
      HAML

      expect(render(source, value: 1)).to eq("one\n")
      expect(render(source, value: 2)).to eq("two\n")
      expect(render(source, value: 3)).to eq("other\n")
    end
  end

  describe 'filters' do
    it 'keeps adjacent JavaScript expressions separate across nested and quoted braces' do
      source = [':javascript', '  show(#{name}#{ { key: "}}}" }.fetch(:key) }#{__LINE__});', '  show(#{name});'].join("\n")
      expect(Hamli::Template.new { source }.render(Object.new, name: '<&')).to eq("<script>\n  show(<&}}}2);\n  show(<&);\n</script>\n")
    end

    ["\n", "\r\n", "\r"].each do |newline|
      it "keeps Ruby filter assignments and line numbers with #{newline.inspect}" do
        source = [':ruby', '  x = 42', '  line = __LINE__', '= x', '= line', '= __LINE__'].join(newline)
        expect(Hamli::Template.new { source }.render).to eq("42\n3\n6\n")
      end

      it "renders plain text with #{newline.inspect}" do
        expect(Hamli::Template.new { ":plain#{newline}  hello" }.render).to eq("hello\n")
      end

      it "interpolates plain text with #{newline.inspect}" do
        source = [':plain', '  hello', '  line #{__LINE__}'].join(newline)
        expect(Hamli::Template.new { source }.render).to eq("hello\nline 3\n\n")
      end

      it "keeps line numbers inside and after multiline plain interpolation with #{newline.inspect}" do
        source = [':plain', '  a#{1 +', '    __LINE__}b', '= __LINE__'].join(newline)
        expect(Hamli::Template.new { source }.render).to eq("a4b\n\n4\n")
      end

      it "keeps line numbers inside multiline Markdown interpolation with #{newline.inspect}" do
        source = [':markdown', '  hello', '  line #{1 +', '    __LINE__}'].join(newline)
        expect(Hamli::Template.new { source }.render).to eq("<p>hello\nline 5</p>\n\n")
      end
    end

    it 'keeps line numbers after skipped blank lines' do
      source = <<~'HAML'.chomp
        :preserve

          #{__LINE__}
        :javascript

          #{__LINE__}
        = __LINE__
      HAML
      expect(Hamli::Template.new { source }.render).to eq("3&#x000A;\n<script>\n  6\n</script>\n7\n")
    end

    it 'escapes static text at compile time and interpolated values at render time' do
      static = described_class.compile(<<~HAML.chomp)
        :escaped
          <&>
      HAML
      interpolated = described_class.compile(<<~'HAML'.chomp)
        :escaped
          #{value}
      HAML

      expect(static).to include('&lt;&amp;&gt;')
      expect(static).not_to include('html_escape')
      expect(interpolated).to include('html_escape')
    end

    it 'keeps ERB line numbers with and without skipped blank lines' do
      lines = [":erb\n  <%= __LINE__ %>", ":erb\n\n  <%= __LINE__ %>"].map do |source|
        Hamli::Template.new { source }.render.to_i
      end
      expect(lines.last - lines.first).to eq(1)
    end

    it 'uses template locals, Haml assignments and the receiver inside ERB' do
      scope = Object.new
      scope.instance_variable_set(:@prefix, 'Hello')
      scope.define_singleton_method(:greet) { |name| "Hi #{name}" }
      source = <<~HAML.chomp
        - name = user.upcase
        :erb
          <p><%= greet(name) %> <%= @prefix %></p>
      HAML
      expect(Hamli::Template.new { source }.render(scope, user: 'Ada')).to eq("<p>Hi ADA Hello</p>\n\n")
    end

    it 'keeps Haml interpolation literal and escapes only the surrounding Haml expressions' do
      source = <<~'HAML'.chomp
        = value
        :erb
          #{missing} <%= value %>
        = value
      HAML
      expect(Hamli::Template.new { source }.render(Object.new, value: '<b>')).to eq("&lt;b&gt;\n\#{missing} <b>\n\n&lt;b&gt;\n")
    end

    it 'names the optional gems when no ERB engine is available' do
      allow(Tilt).to receive(:[]).with('t.erb').and_raise(LoadError)

      expect { described_class.compile(':erb') }.to raise_error(LoadError, /tilt and erb/)
    end

    it 'raises ERB errors at render time, not compile time' do
      source = <<~HAML.chomp
        :erb
          <%= raise 'boom' %>
      HAML

      expect { described_class.compile(source) }.not_to raise_error
      expect { Hamli::Template.new { source }.render }.to raise_error(RuntimeError, 'boom')
    end

    it 'converts the interpolated body on each render' do
      template = Hamli::Template.new { ":markdown\n  Hello, \#{name}!" }

      expect(template.render(Object.new, name: '**Ruby**')).to eq("<p>Hello, <strong>Ruby</strong>!</p>\n\n")
      expect(template.render(Object.new, name: 'Haml')).to eq("<p>Hello, Haml!</p>\n\n")
    end

    it 'names the optional gems when no Markdown engine is available' do
      allow(Tilt).to receive(:[]).with('t.markdown').and_raise(LoadError)

      expect { described_class.compile(':markdown') }.to raise_error(LoadError, /tilt and redcarpet/)
    end

    it 'compiles a Markdown filter without interpolation to static HTML' do
      expect(described_class.compile(<<~HAML.chomp)).not_to include('render_with_tilt')
        :markdown
          # Haml
      HAML
    end

    it 'renders an interpolated Markdown filter at render time, not compile time' do
      allow(Tilt).to receive(:[]).with('t.markdown').and_raise(LoadError)
      compiled = described_class.compile(<<~'HAML'.chomp)
        :markdown
          # #{name}
      HAML
      scope = Struct.new(:name).new('Haml')
      expect(compiled).to include('render_with_tilt')
      expect { scope.instance_eval(compiled) }.to raise_error(LoadError, /tilt and redcarpet/)
    end

    it 'compiles nested Sass to static CSS' do
      source = <<~HAML.chomp
        :sass
          .card
            a
              padding: 1px + 2px
      HAML

      expect(described_class.compile(source)).not_to include('render_with_tilt')
      expect(Hamli::Template.new { source }.render).to eq("<style>\n  .card a {\n    padding: 3px; }\n</style>\n")
    end

    it 'renders unescaped Ruby expressions in indented Sass' do
      source = <<~'HAML'.chomp
        :sass
          .card
            content: "#{value}"
      HAML

      expect(Hamli::Template.new { source }.render(Object.new, value: '<&>'))
        .to eq("<style>\n  .card {\n    content: \"<&>\"; }\n</style>\n")
    end

    it 'keeps style and sibling newlines around nested SCSS' do
      source = "%head\r\n  :scss\r\n    $size: 3px;\r\n    a { padding: $size; }\r\n%p next"

      expect(Hamli::Template.new { source }.render).to eq("<head>\n<style>\n  a {\n    padding: 3px; }\n</style>\n</head>\n<p>next</p>\n")
    end

    it 'evaluates SCSS expressions on every render' do
      template = Hamli::Template.new { ":scss\n  .\#{name} { padding: \#{size}px; }" }

      expect(template.render(Object.new, name: 'a', size: 1)).to eq("<style>\n  .a {\n    padding: 1px; }\n</style>\n")
      expect(template.render(Object.new, name: 'b', size: 2)).to eq("<style>\n  .b {\n    padding: 2px; }\n</style>\n")
    end

    it 'names the optional dependencies when Tilt cannot load Sass' do
      allow(Tilt).to receive(:[]).with('t.sass').and_raise(LoadError)

      expect { described_class.compile(':sass') }.to raise_error(LoadError, /tilt.*sass-embedded.*:sass/)
    end

    %w[coffee coffeescript].each do |name|
      context "with :#{name}" do
        it 'interpolates unescaped values at render time and preserves line numbers' do
          source = "%div\n  :#{name}\n    alert '\#{value}:\#{__LINE__}'\n= __LINE__"
          template = Hamli::Template.new { source }

          %w[<&> hello].each do |value|
            expect(template.render(Object.new, value:)).to eq("<div>\n<script>\n  (function() {\n    alert('#{value}:3');\n  \n  }).call(this);\n</script>\n</div>\n4\n")
          end
        end

        it 'names the optional gems when CoffeeScript is missing' do
          allow(Tilt).to receive(:[]).with('t.coffee').and_raise(LoadError)

          expect { described_class.compile(":#{name}") }.to raise_error(LoadError, /tilt and coffee-script/)
        end
      end
    end

    it 'suggests a JavaScript runtime when ExecJS cannot find one' do
      require 'coffee_script'
      allow(CoffeeScript).to receive(:compile).and_raise(ExecJS::RuntimeUnavailable)

      expect { described_class.compile(':coffee') }.to raise_error(LoadError, /Node.js/)
    end

    describe 'indentation and interpolation' do
      context 'with a template literal in a second JavaScript filter' do
        let(:haml) do
          <<~HAML.chomp
            :javascript
             void 0;
            :javascript
               const text = `a
               b`;
          HAML
        end

        let(:html) do
          <<~HTML
            <script>
              void 0;
            </script>
            <script>
                const text = `a
                b`;
            </script>
          HTML
        end

        it { expect(render(haml)).to eq(html) }
      end

      context 'with nested JavaScript' do
        let(:haml) do
          <<~HAML.chomp
            %div
              :javascript
                if (ok) {
                  run();
                }
          HAML
        end

        let(:html) do
          <<~HTML
            <div>
            <script>
              if (ok) {
                run();
              }
            </script>
            </div>
          HTML
        end

        it { expect(render(haml)).to eq(html) }
      end

      context 'with a multiline JavaScript interpolation' do
        let(:haml) do
          <<~'HAML'
            :javascript
              x = #{[1,
                2].size};
          HAML
        end

        let(:html) do
          <<~HTML
            <script>
              x = 2;
            </script>
          HTML
        end

        it { expect(render(haml)).to eq(html) }
      end

      it 'keeps indentation and blank lines around multiline interpolations with CRLF' do
        source = ":javascript\r\n  if (ok) {\r\n    log(\"名前\", \#{[1,\r\n      2].size}, \#{3});\r\n\r\n  }"

        expect(render(source)).to eq("<script>\n  if (ok) {\n    log(\"名前\", 2, 3);\n  \n  }\n</script>\n")
      end

      context 'with multiline expressions in an escaped filter' do
        let(:haml) do
          <<~'HAML'.chomp
            :escaped
              <#{[1,
                2].join('&')}>
          HAML
        end

        let(:html) do
          <<~HTML
            &lt;1&amp;2&gt;
          HTML
        end

        it { expect(render(haml)).to eq(html) }
      end

      context 'with escaped and unescaped occurrences of the same expression' do
        let(:haml) do
          <<~'HAML'
            :plain
              \#{1} #{1}
          HAML
        end

        let(:html) do
          <<~'HTML'
            #{1} 1

          HTML
        end

        it { expect(render(haml)).to eq(html) }
      end
    end

    describe 'line breaks' do
      it 'renders an empty plain filter as a newline' do
        expect(render(':plain')).to eq("\n")
      end

      context 'with an empty plain filter before a multiline expression' do
        let(:haml) do
          <<~HAML
            :plain
            = { :a => "Bar",      |
                :b => "Baz" }[:a] |
          HAML
        end

        let(:html) do
          <<~HTML

            Bar
          HTML
        end

        it { expect(render(haml)).to eq(html) }
      end

      context 'with an empty plain filter between preformatted lines' do
        let(:haml) do
          <<~HAML.chomp
            %pre
              Foo
              :plain
              Bar
          HAML
        end

        let(:html) do
          <<~HTML
            <pre>Foo

            Bar</pre>
          HTML
        end

        it { expect(render(haml)).to eq(html) }
      end

      context 'with line numbers across a Ruby filter' do
        let(:haml) do
          <<~HAML.chomp
            :ruby
              line = __LINE__
            = line
            = __LINE__
          HAML
        end

        let(:html) do
          <<~HTML
            2
            4
          HTML
        end

        it { expect(render(haml)).to eq(html) }
      end
    end
  end

  describe 'doctypes' do
    context 'with an HTML5 doctype' do
      let(:haml) do
        <<~HAML.chomp
          !!! 5
        HAML
      end

      let(:html) do
        <<~HTML
          <!DOCTYPE html>
        HTML
      end

      it { expect(render(haml)).to eq(html) }
    end
  end

  describe 'text' do
    context 'with multiple lines inside code' do
      let(:haml) do
        <<~HAML.chomp
          %code
            a
            b
        HAML
      end

      let(:html) do
        <<~HTML
          <code>a
          b</code>
        HTML
      end

      it { expect(render(haml)).to eq(html) }
    end

    it 'renders quotes in a literal' do
      source = %q(= "'>\"")
      expect(render(source)).to eq("&#39;&gt;&quot;\n")
    end
  end

  describe 'interpolation' do
    context 'with interpolated text' do
      let(:haml) do
        <<~'HAML'.chomp
          %p Hello #{name}
        HAML
      end

      let(:html) do
        <<~HTML
          <p>Hello &lt;Ruby&gt;</p>
        HTML
      end

      it { expect(render(haml, name: '<Ruby>')).to eq(html) }
    end

    describe 'variable interpolation' do
      let(:view) do
        Object.new.tap { |object| object.instance_variable_set(:@foo, '<IVAR>') }
      end

      {
        '#@@foo' => %(<div id="@@foo"></div>\n),
        '%p #@@foo' => "<p>\#@@foo</p>\n",
        '%p #$ 5' => "<p>\#$ 5</p>\n",
        '%p #@1' => "<p>\#@1</p>\n",
        '%p #$1a' => "<p>\#$1a</p>\n"
      }.each do |template, html|
        it "leaves #{template.inspect} unchanged where Haml fails to compile" do
          expect(Hamli::Template.new { template }.render(view)).to eq(html)
        end
      end
    end
  end

  describe 'indentation and line endings' do
    ["\n", "\r\n"].each do |newline|
      context "with #{newline.inspect} line endings" do
        define_method(:render_lines) do |*lines, **locals|
          render(lines.join(newline), **locals)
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

  describe 'line continuations' do
    it 'joins pipe-terminated text and preserves the space before the final pipe' do
      source = <<~HAML.chomp
        a |
          b |
        c
      HAML

      expect(render(source)).to eq("a b \nc\n")
    end

    it 'joins interpolated text across blank lines without losing escaping' do
      expect(render("a |  \r\n\r\n  \#{value} |", value: '<')).to eq("a &lt; \n")
    end

    context 'with pipe-continued hash attributes' do
      let(:haml) do
        <<~HAML.chomp
          %input{ |
            type: "checkbox" |
          } |
          %hr
        HAML
      end

      let(:html) do
        <<~HTML
          <input type="checkbox">
          <hr>
        HTML
      end

      it { expect(render(haml)).to eq(html) }
    end

    context 'with Ruby operators and block parameters in multiline attributes' do
      let(:haml) do
        <<~HAML.chomp
          %p{title: [1].map { |x |
            x |
            2 }.first || 0}
        HAML
      end

      let(:html) do
        <<~HTML
          <p title="3"></p>
        HTML
      end

      it { expect(render(haml)).to eq(html) }
    end

    it 'joins arguments inside a text interpolation' do
      source = <<~'HAML'.chomp
        x = #{ "a". |
          slice(0, |
          1) } |
      HAML

      expect(render(source)).to eq("x = a \n")
    end

    it 'joins a method call without evaluating a pipe operator' do
      source = <<~'HAML'.chomp
        x = #{ "a". |
          upcase } |
      HAML

      expect(render(source)).to eq("x = A \n")
    end

    context 'with trailing whitespace in joined inline text' do
      let(:haml) do
        <<~HAML.chomp
          %p a |
            b |
        HAML
      end

      let(:html) do
        <<~HTML
          <p>a b</p>
        HTML
      end

      it { expect(render(haml)).to eq(html) }
    end

    context 'with literal pipes and block parameters' do
      let(:haml) do
        <<~HAML.chomp
          a|
          - [1].each do |x |
            = x
        HAML
      end

      let(:html) do
        <<~HTML
          a|
          1
        HTML
      end

      it { expect(render(haml)).to eq(html) }
    end

    context 'with pipe-terminated Ruby followed by text' do
      let(:haml) do
        <<~HAML.chomp
          = 'a' +  |
            'b' + |
            'c' |
          'd'
        HAML
      end

      let(:html) do
        <<~HTML
          abc
          'd'
        HTML
      end

      it { expect(render(haml)).to eq(html) }
    end

    context 'with line numbers after multiline attributes in a branch' do
      let(:haml) do
        <<~HAML.chomp
          - if true
            %p{a: 1 + 1,
              b: 2 + 2}
            = __LINE__
        HAML
      end

      let(:html) do
        <<~HTML
          <p a="2" b="4"></p>
          4
        HTML
      end

      it { expect(render(haml)).to eq(html) }
    end

    it 'reports the opening brace of unclosed hash attributes' do
      expect { render(<<~HAML.chomp) }.to raise_error(ArgumentError, /Line 2: unclosed attribute hash/)
        %div
          %p{title: 'x'
      HAML
    end
  end

  describe 'encoding' do
    def render_encoded_source(source)
      Object.new.instance_eval(described_class.compile(source))
    end

    it 'strips a UTF-8 BOM without changing the original binary string' do
      expect(Object.new.instance_eval(described_class.compile("\uFEFF%p 日本".b.freeze))).to eq("<p>日本</p>\n")
      expect(Object.new.instance_eval(described_class.compile("\uFEFF%br"))).to eq("<br>\n")
    end

    it 'renders static text, attributes and Ruby literals in a declared encoding' do
      source = "-# coding: Windows-31J\n".b +
               "%p(title='日本') 日本語 \#{'語'}".encode('Windows-31J').b
      expect(render_encoded_source(source.freeze)).to eq("<p title=\"日本\">日本語 語</p>\n")
    end

    it 'renders a source tagged with a non-UTF-8 encoding without a declaration' do
      expect(render_encoded_source('%p 日本語'.encode('Windows-31J'))).to eq("<p>日本語</p>\n")
      expect(render_encoded_source('%p 日本語'.encode('UTF-16LE'))).to eq("<p>日本語</p>\n")
    end

    it 'renders other declared encodings and the Emacs-style declaration' do
      euc = "-# coding: EUC-JP\n".b + '%p 日本'.encode('EUC-JP').b
      emacs = "-# -*- coding: Windows-31J -*-\n".b + '%p 日本'.encode('Windows-31J').b
      expect(render_encoded_source(euc)).to eq("<p>日本</p>\n")
      expect(render_encoded_source(emacs)).to eq("<p>日本</p>\n")
    end

    it 'renders a declared encoding after a UTF-8 BOM' do
      source = "\xEF\xBB\xBF-# coding: Windows-31J\n".b + '%p 日本'.encode('Windows-31J').b
      expect(render_encoded_source(source)).to eq("<p>日本</p>\n")
    end

    it 'does not apply an encoding declaration after the first line' do
      source = "-# hello\n-# coding: Windows-31J\n".b + '%p 日本'.encode('Windows-31J').b
      expect { described_class.compile(source) }.to raise_error(Hamli::TemplateError, /Line 3: invalid UTF-8/)
    end

    it 'reports an unknown declared encoding' do
      expect { described_class.compile(<<~HAML.chomp) }
        -# coding: NoSuchEncoding
        %p hi
      HAML
        .to raise_error(Hamli::TemplateError, /Line 1: unknown encoding NoSuchEncoding/)
    end

    it 'reports an unsupported declared encoding' do
      expect { described_class.compile(<<~HAML.chomp) }
        -# coding: binary
        %p hi
      HAML
        .to raise_error(Hamli::TemplateError, /Line 1: unsupported encoding ASCII-8BIT/)
      expect { described_class.compile(<<~HAML.chomp) }
        -# coding: UTF-7
        %p hi
      HAML
        .to raise_error(Hamli::TemplateError, /Line 1: unsupported encoding UTF-7/)
    end

    it 'reports the line containing an invalid byte in a declared encoding' do
      source = "-# coding: Windows-31J\r\n%p ok\r\n%p a\x82 b".b
      expect { described_class.compile(source) }
        .to raise_error(Hamli::TemplateError, /Line 3: invalid Windows-31J character/) do |error|
          expect(error.location.slice.b).to eq("\x82".b)
        end
    end

    it 'reports a character that cannot be converted to UTF-8' do
      source = "-# coding: Windows-31J\n%p a\x82@b".b
      expect { described_class.compile(source) }
        .to raise_error(Hamli::TemplateError, /Line 2: Windows-31J character cannot be converted to UTF-8/)
    end

    it 'converts templates in encodings that are not ASCII compatible' do
      %w[UTF-16BE UTF-16LE UTF-32BE UTF-32LE].each do |encoding|
        expect(described_class.compile(<<~HAML.encode(encoding))).to eq(described_class.compile("%p あ\n"))
          %p あ
        HAML
      end
    end

    it 'reports the line containing an invalid UTF-16 character' do
      source = ("%p ok\n%p x".encode('UTF-16LE').b + "\x00\xD8".b).force_encoding('UTF-16LE')
      expect { described_class.compile(source) }
        .to raise_error(Hamli::TemplateError, /Line 2: invalid UTF-16LE character/)
    end

    it 'reports the line containing an invalid UTF-8 byte' do
      expect { described_class.compile("foo\r\nbar\r\nb\xFEaz".b) }.to raise_error(ArgumentError, /Line 3: invalid UTF-8/)
    end
  end

  describe 'errors' do
    it 'rejects invalid indentation' do
      expect { described_class.compile('  %a') }.to raise_error(ArgumentError, /Line 1/)
    end

    it 'raises a template error for invalid nesting' do
      expect { described_class.compile(<<~HAML.chomp) }.to raise_error(Hamli::TemplateError, /Line 1: cannot nest/)
        %p= 1
          %b hi
      HAML
    end

    it 'distinguishes an unknown filter from a syntax error' do
      source = <<~HAML.chomp
        %div
          :custom
            hi
      HAML

      expect(described_class.parse(source)).to be_success
      expect { described_class.compile(source) }.to raise_error(Hamli::UnsupportedFeatureError)
      expect(Hamli::UnsupportedFeatureError.superclass).to eq(StandardError)
    end

    def compilation_error(source, filename: 'app/views/pages/show.html.hamli')
      described_class.compile(source, filename: filename)
      raise 'expected Hamli::TemplateError'
    rescue Hamli::TemplateError => e
      e
    end

    def expect_original_location(error, source, slice, line:)
      location = error.location
      expect(location.source.text.b).to eq(source.b)
      expect(location.source.text.encoding).to eq(source.encoding)
      expect(location.slice.b).to eq(slice.b)
      expect(source.b.byteslice(location.start_byte_offset...location.end_byte_offset)).to eq(slice.b)
      expect(source.byteslice(location.start_byte_offset...location.end_byte_offset).b).to eq(slice.b)
      expect(source.byteslice(location.start_byte_offset, location.byte_length).b).to eq(slice.b)
      if source.encoding.ascii_compatible?
        expect(source[location.start_character_offset...location.end_character_offset].b).to eq(slice.b)
      else
        expect(location.start_character_offset).to eq(location.start_byte_offset)
        expect(location.end_character_offset).to eq(location.end_byte_offset)
      end
      expect(location.start_line).to eq(line)
      expect(error.line).to eq(line)
      expect(error.filename).to eq('app/views/pages/show.html.hamli')
    end

    describe 'syntax errors' do
      it 'includes the filename and line in a syntax error' do
        expect { described_class.compile(<<~HAML.chomp, filename: 'app/views/pages/show.html.hamli') }
          %div
            %p
           %b
        HAML
          .to raise_error(Hamli::TemplateError, 'app/views/pages/show.html.hamli:3: unexpected indentation') do |error|
            expect(error).to have_attributes(filename: 'app/views/pages/show.html.hamli', line: 3, location: have_attributes(start_line: 3))
          end
      end

      it 'keeps the previous syntax error message without a filename' do
        expect { described_class.compile('  %a') }.to raise_error(Hamli::TemplateError, 'Line 1: unexpected indentation') do |error|
          expect(error).to have_attributes(filename: nil, line: 1)
        end
        expect { described_class.compile('  %a', filename: '') }.to raise_error(Hamli::TemplateError, 'Line 1: unexpected indentation')
      end

      it 'reports the first diagnostic at its normalized location' do
        expect { described_class.compile("\uFEFF%div\n  =".b) }.to raise_error(Hamli::TemplateError) do |error|
          expect(error.line).to eq(2)
          expect(error.location.start_character_column).to eq(2)
        end
      end

      it 'reports the offending attribute on the continuation line' do
        source = "%p(foo='bar'\r\n日本 'bad')"
        expect { described_class.compile(source) }.to raise_error(Hamli::TemplateError) do |error|
          expect(error.line).to eq(2)
          expect(error.message).to include('invalid attribute list')
        end
      end

      it 'maps a syntax error in a declared Windows-31J template with CRLF back to the original bytes' do
        source = "-# coding: Windows-31J\r\n".b + "%p 猫\r\n%p 犬\r\n  %span 猫\r\n".encode('Windows-31J').b
        error = compilation_error(source)

        expect(error.message).to eq('app/views/pages/show.html.hamli:4: unexpected indentation')
        expect_original_location(error, source, "%span \x94L\r\n".b, line: 4)
        expect(error.location.start_character_column).to eq(2)
      end

      it 'maps a syntax error in a declared Windows-31J template tagged as UTF-8 back to the original bytes' do
        source = ("-# coding: Windows-31J\n".b + "%p 猫\n= \n".encode('Windows-31J').b).force_encoding('UTF-8')
        error = compilation_error(source)

        expect(error.message).to eq('app/views/pages/show.html.hamli:3: expected Ruby expression')
        expect_original_location(error, source, '='.b, line: 3)
      end

      it 'maps a syntax error after a UTF-8 BOM and a Windows-31J declaration back to the original bytes' do
        source = "\xEF\xBB\xBF-# coding: Windows-31J\n".b + "%p 猫\n= \n".encode('Windows-31J').b
        error = compilation_error(source)

        expect_original_location(error, source, '='.b, line: 3)
        expect(error.location.start_byte_offset).to eq(source.b.byteindex('='))
      end

      it 'maps a syntax error in a declared ISO-2022-JP template back to the original bytes' do
        source = "-# coding: ISO-2022-JP\n".b + "%p 猫\n  犬\n".encode('ISO-2022-JP').b
        error = compilation_error(source)

        expect(error.message).to eq('app/views/pages/show.html.hamli:3: unexpected indentation')
        expect_original_location(error, source, "\e$B8$\e(B\n".b, line: 3)
      end

      it 'maps a syntax error in a UTF-16LE template without a BOM back to the original bytes' do
        source = "%p 猫\n= \n".encode('UTF-16LE')
        error = compilation_error(source)

        expect_original_location(error, source, '='.encode('UTF-16LE'), line: 2)
        expect(error.location.start_byte_offset).to eq(source.b.byteindex('='.encode('UTF-16LE').b))
      end

      it 'maps a syntax error in a UTF-16LE template with a BOM and CRLF back to the original bytes' do
        source = "\uFEFF%p 猫\r\n= \r\n".encode('UTF-16LE')
        error = compilation_error(source)

        expect_original_location(error, source, '='.encode('UTF-16LE'), line: 2)
      end

      it 'maps a syntax error in a UTF-16BE template back to the original bytes' do
        source = "%p 猫\r\n= \r\n".encode('UTF-16BE')
        error = compilation_error(source)

        expect_original_location(error, source, '='.encode('UTF-16BE'), line: 2)
      end

      it 'keeps byte offsets and restores character offsets for an ASCII-8BIT UTF-8 template' do
        source = "%p 猫\n= \n".b
        error = compilation_error(source)

        expect_original_location(error, source, '='.b, line: 2)
        expect(error.location.start_character_offset).to eq(7)
        expect(described_class.parse(source).errors.first.location.start_character_offset).to eq(error.location.start_character_offset)
      end

      it 'keeps the original location of a UTF-8 syntax error' do
        source = "%p 猫\n= \n"
        error = compilation_error(source)

        expect_original_location(error, source, '=', line: 2)
        expect(error.location.start_character_offset).to eq(5)
      end

      it 'does not build an offset map while compiling a valid template' do
        source = "-# coding: Windows-31J\n".b + '%p 猫'.encode('Windows-31J').b
        allow(described_class.const_get(:OriginalOffsetMap)).to receive(:new).and_call_original

        expect(Object.new.instance_eval(described_class.compile(source))).to eq("<p>猫</p>\n")
        expect(described_class.const_get(:OriginalOffsetMap)).not_to have_received(:new)
      end

      it 'builds an offset map only after a syntax error in a converted template' do
        source = "-# coding: Windows-31J\n".b + "%p 猫\n= \n".encode('Windows-31J').b
        allow(described_class.const_get(:OriginalOffsetMap)).to receive(:new).and_call_original

        expect { described_class.compile(source) }.to raise_error(Hamli::TemplateError)
        expect(described_class.const_get(:OriginalOffsetMap)).to have_received(:new).once
      end
    end

    describe 'encoding errors' do
      it 'includes the filename and line in an encoding error' do
        expect { described_class.compile(<<~HAML.chomp, filename: 'app/views/pages/show.html.hamli') }
          -# coding: NoSuchEncoding
          %p hi
        HAML
          .to raise_error(Hamli::TemplateError, 'app/views/pages/show.html.hamli:1: unknown encoding NoSuchEncoding')
      end

      it 'reports an invalid byte in a declared Windows-31J template on the original input' do
        source = "-# coding: Windows-31J\r\n%p ok\r\n%p a\x82 b".b
        error = compilation_error(source)

        expect(error.message).to eq('app/views/pages/show.html.hamli:3: invalid Windows-31J character')
        expect_original_location(error, source, "\x82".b, line: 3)
        expect(error.location.start_byte_column).to eq(4)
      end

      it 'reports an undefined Windows-31J conversion on the original input' do
        source = "-# coding: Windows-31J\n".b + "%p 猫\n".encode('Windows-31J').b + "%p \x82@b\n".b
        error = compilation_error(source)

        expect(error.message).to eq('app/views/pages/show.html.hamli:3: Windows-31J character cannot be converted to UTF-8')
        expect_original_location(error, source, "\x82@".b, line: 3)
      end

      it 'keeps the UTF-8 BOM in the location of an invalid byte in a declared Windows-31J template' do
        source = "\xEF\xBB\xBF-# coding: Windows-31J\r\n".b + "%p 猫\r\n".encode('Windows-31J').b + "%p a\x82 b\r\n".b
        error = compilation_error(source)

        expect_original_location(error, source, "\x82".b, line: 3)
        expect(error.location.start_byte_offset).to eq(source.b.byteindex("\x82".b))
      end

      it 'keeps the UTF-8 BOM in the location of an unknown encoding declaration' do
        source = "\xEF\xBB\xBF-# coding: NoSuchEncoding\n%p hi\n".b
        error = compilation_error(source)

        expect(error.message).to eq('app/views/pages/show.html.hamli:1: unknown encoding NoSuchEncoding')
        expect_original_location(error, source, 'NoSuchEncoding', line: 1)
        expect(error.location.start_byte_offset).to eq(14)
      end

      it 'keeps the UTF-8 BOM in the location of an unsupported Emacs-style encoding declaration' do
        source = "\xEF\xBB\xBF-# -*- coding: UTF-7 -*-\r\n%p hi\r\n".b
        error = compilation_error(source)

        expect(error.message).to eq('app/views/pages/show.html.hamli:1: unsupported encoding UTF-7')
        expect_original_location(error, source, 'UTF-7', line: 1)
      end

      it 'reports an unknown encoding declaration without a BOM on the original input' do
        source = "-# coding: NoSuchEncoding\r\n%p hi\r\n".b
        error = compilation_error(source)

        expect_original_location(error, source, 'NoSuchEncoding', line: 1)
      end

      it 'reports an invalid ISO-2022-JP sequence on the original input' do
        source = "-# coding: ISO-2022-JP\n".b + "%p 猫\n".encode('ISO-2022-JP').b + "%p \e$B!\n".b
        error = compilation_error(source)

        expect(error.message).to eq('app/views/pages/show.html.hamli:3: invalid ISO-2022-JP character')
        expect_original_location(error, source, "\e".b, line: 3)
      end

      it 'reports an invalid UTF-16LE surrogate on the original input' do
        source = ("%p ok\n%p x".encode('UTF-16LE').b + "\x00\xD8".b).force_encoding('UTF-16LE')
        error = compilation_error(source)

        expect(error.message).to eq('app/views/pages/show.html.hamli:2: invalid UTF-16LE character')
        expect_original_location(error, source, "\x00\xD8".b, line: 2)
      end

      it 'reports an invalid UTF-16LE surrogate after a BOM and CRLF lines on the original input' do
        source = ("\uFEFF%p 猫\r\n%p ok\r\n%p x".encode('UTF-16LE').b + "\x00\xD8".b + "\r\x00\n\x00".b).force_encoding('UTF-16LE')
        error = compilation_error(source)

        expect_original_location(error, source, "\x00\xD8".b, line: 3)
        expect(error.location.start_byte_offset).to eq(source.b.byteindex("\x00\xD8".b))
      end

      it 'reports an incomplete UTF-16LE byte at the end on the original input' do
        source = ("%p ok\r\n%p x\r\n".encode('UTF-16LE').b + "\x41".b).force_encoding('UTF-16LE')
        error = compilation_error(source)

        expect_original_location(error, source, 'A', line: 3)
      end

      it 'reports an invalid UTF-16BE surrogate after a BOM on the original input' do
        source = ("\uFEFF%p 猫\n%p x".encode('UTF-16BE').b + "\xD8\x00".b).force_encoding('UTF-16BE')
        error = compilation_error(source)

        expect_original_location(error, source, "\xD8\x00".b, line: 2)
      end

      it 'reports an invalid surrogate in a UTF-16 template with a little endian BOM on the original input' do
        source = ("\uFEFF%p 猫\n%p ok\n%p x".encode('UTF-16LE').b + "\x00\xD8".b).force_encoding('UTF-16')
        error = compilation_error(source)

        expect(error.message).to eq('app/views/pages/show.html.hamli:3: invalid UTF-16 character')
        expect_original_location(error, source, "\x00\xD8".b, line: 3)
      end

      it 'reports an invalid surrogate in a UTF-16 template with a big endian BOM on the original input' do
        source = ("\uFEFF%p 猫\n%p x".encode('UTF-16BE').b + "\xD8\x00".b).force_encoding('UTF-16')
        error = compilation_error(source)

        expect_original_location(error, source, "\xD8\x00".b, line: 2)
      end

      it 'reports a UTF-16 template without a BOM at the start of the original input' do
        source = "%p a\n".encode('UTF-16BE').force_encoding('UTF-16')
        error = compilation_error(source)

        expect(error.message).to eq('app/views/pages/show.html.hamli:1: invalid UTF-16 character')
        expect_original_location(error, source, "\x00%".b, line: 1)
      end

      it 'reports an invalid UTF-32LE character after a BOM on the original input' do
        source = ("\uFEFF%p 猫\r\n%p x".encode('UTF-32LE').b + "\x00\x00\x11\x00".b).force_encoding('UTF-32LE')
        error = compilation_error(source)

        expect_original_location(error, source, "\x00\x00\x11\x00".b, line: 2)
      end

      it 'reports an invalid character in a UTF-32 template with a little endian BOM on the original input' do
        source = ("\uFEFF%p 猫\n%p x".encode('UTF-32LE').b + "\x00\x00\x11\x00".b).force_encoding('UTF-32')
        error = compilation_error(source)

        expect_original_location(error, source, "\x00\x00\x11\x00".b, line: 2)
      end

      it 'does not build an offset map when encoding conversion fails' do
        source = ("%p ok\n%p x".encode('UTF-16LE').b + "\x00\xD8".b).force_encoding('UTF-16LE')
        allow(described_class.const_get(:OriginalOffsetMap)).to receive(:new).and_call_original

        expect { described_class.compile(source) }.to raise_error(Hamli::TemplateError)
        expect(described_class.const_get(:OriginalOffsetMap)).not_to have_received(:new)
      end

      it 'does not build an offset map while compiling a valid UTF-16 template' do
        allow(described_class.const_get(:OriginalOffsetMap)).to receive(:new).and_call_original

        expect(described_class.compile("\uFEFF%p 猫\n".encode('UTF-16BE'))).to eq(described_class.compile("%p 猫\n"))
        expect(described_class.const_get(:OriginalOffsetMap)).not_to have_received(:new)
      end
    end

    describe 'unsupported features' do
      it 'locates the unknown filter' do
        source = <<~HAML.chomp
          %div
            :custom
              hi
        HAML

        expect { described_class.compile(source) }.to raise_error(Hamli::UnsupportedFeatureError, 'Line 2: unsupported filter custom') do |error|
          expect(error.line).to eq(2)
          expect(error.location.start_character_column).to eq(2)
        end
      end

      it 'includes the filename in an unsupported filter error' do
        expect { described_class.compile(<<~HAML.chomp, filename: 'app/views/pages/show.html.hamli') }
          %div
            :custom
              hi
        HAML
          .to raise_error(Hamli::UnsupportedFeatureError, 'app/views/pages/show.html.hamli:2: unsupported filter custom') do |error|
            expect(error).to have_attributes(filename: 'app/views/pages/show.html.hamli', line: 2, location: have_attributes(start_character_column: 2))
          end
      end
    end
  end

  describe 'options' do
    def supported_options
      {
        attr_quote: "'",
        autoclose: %w[br],
        buffer: '_buf',
        disable_capture: true,
        escape_attrs: false,
        escape_html: false,
        filename: 'app/views/pages/show.html.hamli',
        format: :xhtml,
        rails: true,
        remove_whitespace: true,
        save_buffer: true,
        use_html_safe: false
      }
    end

    it 'warns about a misspelled option name without changing the compiled result' do
      compiled = nil
      expect do
        compiled = described_class.compile('%p= "<x>"', escape_hmtl: false)
      end.to output("Hamli: ignoring unknown or unsupported options: :escape_hmtl\n").to_stderr
      expect(Object.new.instance_eval(compiled)).to eq("<p>&lt;x&gt;</p>\n")
    end

    it 'warns about unsupported Haml option names without showing their values' do
      expect do
        described_class.compile('%p hi', generator: 'secret-generator', preamble: 'secret-preamble', streaming: true)
      end.to output("Hamli: ignoring unknown or unsupported options: :generator, :preamble, :streaming\n").to_stderr
    end

    it 'warns about an option name given as a string' do
      expect do
        described_class.compile('%p hi', **{ 'escape_html' => false })
      end.to output(%(Hamli: ignoring unknown or unsupported options: "escape_html"\n)).to_stderr
    end

    it 'does not warn about supported option names' do
      expect do
        described_class.compile('%p hi', **supported_options)
      end.not_to output.to_stderr
    end
  end
end
