# frozen_string_literal: true

require 'active_support/core_ext/string/output_safety'
require 'haml'
require 'hamli/attribute_renderer'
require_relative 'support/template_rendering'

RSpec.describe Hamli do
  include TemplateRendering

  def attribute_locals(name)
    {
      first: { name.to_sym => { a: 1 } },
      missing: { name => nil },
      nested: { name => { a: { x: 1 }, b: 2 } },
      replacement: { name => { a: { y: 3 } } },
      second: { name => { 'b' => 2 } },
      text: { name => 'text' },
      values: { a: 1 }
    }
  end

  def ampersand_locals
    {
      hash: { data: { href: true } },
      new: { foo: { 'bar&baz' => 'hoge' } },
      old: { disabled: true },
      value: 'hoge'
    }
  end

  [
    "%a{ 'bar&baz' => 'hoge' }",
    "%a{ 'bar&baz' => value }",
    "%a{ data: { 'bar&baz' => 'hoge' } }",
    "%a{ aria: { 'bar&baz' => 'hoge' } }",
    "%a{ 'data-bar&baz' => 'hoge' }",
    '%a(data=new){ hash, data: old }'
  ].each do |source|
    it "renders an attribute name containing & like Haml for #{source}" do
      expected = Haml::Template.new { source }.render(Object.new, ampersand_locals)

      expect(Hamli::Template.new { source }.render(Object.new, ampersand_locals)).to eq(expected)
    end
  end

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

  %w[aria data].each do |name|
    [
      "%a{first, #{name}: {b: 2}}",
      '%a{first, second}',
      "%a(#{name}=values){#{name}: {b: 2}}",
      "%a{first, '#{name}' => {'a' => 2, 'b' => 3}}",
      "%a{first, #{name}: {a: 2, b: 3}}",
      '%a{nested, replacement}',
      "%a{first, #{name}: 'text'}",
      "%a{first, #{name}: nil}",
      '%a{missing, first, second}',
      '%a{text, first, second}',
      "%a{**first, #{name}: {b: 2}}"
    ].each do |source|
      it "renders #{name} like Haml for #{source}" do
        locals = attribute_locals(name)
        expected = Haml::Template.new { source }.render(Object.new, locals)

        expect(Hamli::Template.new { source }.render(Object.new, locals)).to eq(expected)
      end
    end

    [
      "%a{ { #{name}: { foo: { bar: 2 } } }, #{name}: { 'foo-bar' => 2 } }",
      "%a{ { #{name}: { 'foo-bar' => 1 } }, #{name}: { foo: { bar: 2 } } }",
      "%a{ { #{name}: { foo: { bar: 1 } } }, #{name}: { 'foo-bar' => 2 } }",
      "%a{ #{name}: { 'foo-bar' => 1, foo: { bar: 2 } } }",
      "%a{ #{name}: { foo: { bar: 2 }, 'foo-bar' => 1 } }",
      "%a{ #{name}: { foo_bar: 1, foo: { bar: 2 } } }",
      "%a{ #{name}: { foo: { 'bar-baz' => 1, bar: { baz: 2 } }, 'foo-bar-baz' => 3 } }",
      "%a{ { #{name}: { foo: { bar: { baz: 2 } } } }, #{name}: { 'foo-bar-baz' => 2 } }",
      "%a{ #{name}: { 'foo-bar' => 1, foo: { bar: x } } }",
      ".c#i{ #{name}: { foo: { bar: 2 }, 'foo-bar' => 1 } }",
      "- h = { #{name}: { 'foo-bar' => 1 } }\n%a{ h, #{name}: { foo: { bar: 2 } } }",
      "- h = { 'foo-bar' => 1 }\n%a(#{name}=h){ #{name}: { foo: { bar: 2 } } }",
      "- a = { #{name}: { 'foo-bar' => 1 } }\n- b = { #{name}: { foo: { bar: 2 } } }\n- c = { #{name}: { 'foo-bar' => 3 } }\n%a{ a, b, c }",
      "%a{ #{name}: { nil => 3 } }",
      "%a{ #{name}: { nil => true } }",
      "%a{ #{name}: { nil => false } }",
      "%a{ #{name}: { foo: { nil => 3 } } }",
      "%a{ #{name}: { foo_bar: { nil => true } } }",
      "%a{ #{name}: { foo: { nil => { nil => 3 } } } }"
    ].each do |source|
      it "renders #{name} like Haml for #{source.inspect}" do
        locals = attribute_locals(name).merge(x: 5)
        expected = Haml::Template.new { source }.render(Object.new, locals)

        expect(Hamli::Template.new { source }.render(Object.new, locals)).to eq(expected)
      end
    end

    it "renders #{name} with a nil key like Haml in xhtml" do
      source = "%a{ #{name}: { nil => true } }"
      expected = Haml::Template.new(format: :xhtml) { source }.render

      expect(Hamli::Template.new(format: :xhtml) { source }.render).to eq(expected)
    end
  end

  describe 'evaluation order and merging' do
    it 'evaluates multiline attributes in source order before sorting the output' do
      values = ['<one>', 'two']
      scope = Object.new
      scope.define_singleton_method(:item) { values.shift }
      source = "%p(z=item\n  a=item\n  b=__LINE__)\n= __LINE__"

      expect(Hamli::Template.new { source }.render(scope)).to eq(%(<p a="two" b="3" z="&lt;one&gt;"></p>\n4\n))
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

    it 'evaluates dynamic values once in source order among literals' do
      calls = []
      source = '%a{title: (calls << 1; "one"), tabindex: 0, href: (calls << 2; "two")}'

      expect(render(source, calls:)).to eq(%(<a href="two" tabindex="0" title="one"></a>\n))
      expect(calls).to eq([1, 2])
    end
  end

  describe 'boolean attributes' do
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

    it 'removes indentation from continued attribute strings' do
      source = "%div{title: \"hello\n  world \#{name}\"}"

      expect(render(source, name: '<&')).to eq(%(<div title="hello\nworld &lt;&amp;"></div>\n))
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

    it 'merges shorthand and computed attributes' do
      expect(render('.box{props}', props: { class: %w[box large] })).to eq(%(<div class="box large"></div>\n))
    end

    it 'handles recursive data attributes' do
      data = { item_id: 42 }
      data[:self] = data

      expect(render('%p{data: data}', data:)).to eq(%(<p data-item-id="42"></p>\n))
    end
  end

  describe 'escaping and invalid attributes' do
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

    it 'rejects nil attribute groups' do
      expect { render('%div{attributes}', attributes: nil) }.to raise_error(ArgumentError, /attributes/)
    end

    it 'locates unsupported attributes discovered during rendering' do
      source = "%br\n%p{**attrs}"

      expect { render(source, attrs: { title: { foo: 1 } }) }.to raise_error(Hamli::UnsupportedFeatureError) do |error|
        expect(error.location.slice).to eq('{**attrs}')
        expect(error.line).to eq(2)
      end
    end
  end
end
