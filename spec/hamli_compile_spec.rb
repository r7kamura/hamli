# frozen_string_literal: true

require 'active_support/core_ext/string/output_safety'
require 'hamli/attribute_renderer'
require_relative 'support/template_rendering'

RSpec.describe Hamli, '.compile' do
  include TemplateRendering

  let(:locals) do
    {}
  end

  shared_examples 'a compiled template' do
    it 'renders the expected HTML' do
      expect(render(haml, **locals)).to eq(html)
    end
  end

  shared_examples 'a template with LF and CRLF line endings' do
    it 'renders the expected HTML with LF input' do
      expect(render(haml, **locals)).to eq(html)
    end

    it 'renders the expected HTML with CRLF input and no final newline' do
      expect(render(haml.chomp.gsub("\n", "\r\n"), **locals)).to eq(html)
    end
  end

  def render_encoded_source(source)
    Object.new.instance_eval(described_class.compile(source))
  end

  def supported_options
    {
      attr_quote: "'",
      autoclose: %w[br],
      buffer: '_buf',
      disable_capture: true,
      escape_attrs: false,
      escape_html: false,
      filename: 'app/views/pages/show.html.haml',
      format: :xhtml,
      rails: true,
      remove_whitespace: true,
      save_buffer: true,
      use_html_safe: false
    }
  end

  context 'with nil input' do
    let(:haml) do
      nil
    end

    it 'rejects non-string sources' do
      expect { described_class.compile(haml) }.to raise_error(ArgumentError, 'Expected template source')
    end
  end

  context 'with multiple dynamic attributes after silent code' do
    let(:haml) do
      <<~HAML
        - values = [1, 2]
        %a{title: values.shift,
           href: values.shift}= __LINE__
      HAML
    end

    it 'assigns the values before appending the opening tag' do
      expect(described_class.compile(haml)).to match(/_hamli_attribute_0, _hamli_attribute_1 = .*_buf << \("<a/m)
    end

    it 'evaluates attributes in source order and preserves the body line number' do
      expect(render(haml)).to eq(%(<a href="2" title="1">3</a>\n))
    end
  end

  context 'with a local named like the output buffer' do
    let(:haml) do
      <<~HAML.chomp
        - __hamli_attribute_0 = 'ok'
        %p{title: name, lang: language}
        = __hamli_attribute_0
      HAML
    end

    let(:html) do
      <<~HTML
        <p lang="en" title="n"></p>
        ok
      HTML
    end

    it 'avoids collisions with the output buffer and template locals' do
      template = Hamli::Template.new(buffer: '_hamli_attribute_0') { haml }

      expect(template.render(Object.new, name: 'n', language: 'en')).to eq(html)
    end
  end

  context 'with Unicode and bracketed attribute names' do
    let(:haml) do
      <<~HAML
        %a{attributes}
      HAML
    end

    let(:locals) do
      { attributes: { '日本語' => '一', '[value]' => 'two' } }
    end

    let(:html) do
      <<~HTML
        <a [value]="two" 日本語="一"></a>
      HTML
    end

    it_behaves_like 'a compiled template'
  end

  it 'rejects an empty attribute name' do
    expect { render('%a{attributes}', attributes: { '' => 'value' }) }
      .to raise_error(ArgumentError, 'Invalid attribute name')
  end

  it 'rejects control characters in Unicode attribute names' do
    expect { render('%a{attributes}', attributes: { "日本\u0085語" => 'value' }) }
      .to raise_error(ArgumentError, 'Invalid attribute name')
  end

  it 'rejects Unicode noncharacters in attribute names' do
    expect { render('%a{attributes}', attributes: { "a\uFDD0" => 'value' }) }
      .to raise_error(ArgumentError, 'Invalid attribute name')
  end

  context 'with the attribute name "bar baz"' do
    let(:haml) do
      <<~HAML.chomp
        %a{ attributes }
      HAML
    end

    it 'rejects an unsafe attribute name "bar baz"' do
      expect do
        Hamli::Template.new { haml }.render(Object.new, { attributes: { 'bar baz' => 'hoge' } })
      end.to raise_error(ArgumentError, 'Invalid attribute name')
    end
  end

  context 'with the attribute name "bar\\"baz"' do
    let(:haml) do
      <<~HAML.chomp
        %a{ attributes }
      HAML
    end

    it 'rejects an unsafe attribute name "bar\\"baz"' do
      expect do
        Hamli::Template.new { haml }.render(Object.new, { attributes: { 'bar"baz' => 'hoge' } })
      end.to raise_error(ArgumentError, 'Invalid attribute name')
    end
  end

  context 'with the attribute name "bar\'baz"' do
    let(:haml) do
      <<~HAML.chomp
        %a{ attributes }
      HAML
    end

    it 'rejects an unsafe attribute name "bar\'baz"' do
      expect do
        Hamli::Template.new { haml }.render(Object.new, { attributes: { "bar'baz" => 'hoge' } })
      end.to raise_error(ArgumentError, 'Invalid attribute name')
    end
  end

  context 'with the attribute name "bar=baz"' do
    let(:haml) do
      <<~HAML.chomp
        %a{ attributes }
      HAML
    end

    it 'rejects an unsafe attribute name "bar=baz"' do
      expect do
        Hamli::Template.new { haml }.render(Object.new, { attributes: { 'bar=baz' => 'hoge' } })
      end.to raise_error(ArgumentError, 'Invalid attribute name')
    end
  end

  context 'with the attribute name "bar/baz"' do
    let(:haml) do
      <<~HAML.chomp
        %a{ attributes }
      HAML
    end

    it 'rejects an unsafe attribute name "bar/baz"' do
      expect do
        Hamli::Template.new { haml }.render(Object.new, { attributes: { 'bar/baz' => 'hoge' } })
      end.to raise_error(ArgumentError, 'Invalid attribute name')
    end
  end

  context 'with the attribute name "bar>baz"' do
    let(:haml) do
      <<~HAML.chomp
        %a{ attributes }
      HAML
    end

    it 'rejects an unsafe attribute name "bar>baz"' do
      expect do
        Hamli::Template.new { haml }.render(Object.new, { attributes: { 'bar>baz' => 'hoge' } })
      end.to raise_error(ArgumentError, 'Invalid attribute name')
    end
  end

  context 'with the attribute name "bar\\tbaz"' do
    let(:haml) do
      <<~HAML.chomp
        %a{ attributes }
      HAML
    end

    it 'rejects an unsafe attribute name "bar\\tbaz"' do
      expect do
        Hamli::Template.new { haml }.render(Object.new, { attributes: { "bar\tbaz" => 'hoge' } })
      end.to raise_error(ArgumentError, 'Invalid attribute name')
    end
  end

  context 'with the attribute name ""' do
    let(:haml) do
      <<~HAML.chomp
        %a{ attributes }
      HAML
    end

    it 'rejects an unsafe attribute name ""' do
      expect do
        Hamli::Template.new { haml }.render(Object.new, { attributes: { '' => 'hoge' } })
      end.to raise_error(ArgumentError, 'Invalid attribute name')
    end
  end

  context 'with multiline attributes with side effects' do
    let(:haml) do
      <<~HAML.chomp
        %p(z=item
          a=item
          b=__LINE__)
        = __LINE__
      HAML
    end

    let(:html) do
      <<~HTML
        <p a="two" b="3" z="&lt;one&gt;"></p>
        4
      HTML
    end

    it 'evaluates multiline attributes in source order before sorting the output' do
      values = ['<one>', 'two']
      scope = Object.new
      scope.define_singleton_method(:item) { values.shift }

      expect(Hamli::Template.new { haml }.render(scope)).to eq(html)
    end
  end

  context 'with unsorted attributes with side effects' do
    let(:haml) do
      <<~HAML.chomp
        %a{title: (calls << 1; "one"), data: {z: (calls << 2; "two"), post_id: (calls << 3; "three")}}
      HAML
    end

    let(:html) do
      <<~HTML
        <a data-post-id="three" data-z="two" title="one"></a>
      HTML
    end

    it 'preserves evaluation order while sorting attributes' do
      calls = []

      expect(render(haml, calls:)).to eq(html)
      expect(calls).to eq([1, 2, 3])
    end
  end

  context 'with multiline fixed-key hash attributes' do
    let(:haml) do
      <<~HAML.chomp
        .item{data: {guid: value},
              class: value}= value
      HAML
    end

    let(:html) do
      %(<div class="item &lt;x&gt;" data-guid="&lt;x&gt;">&lt;x&gt;</div>\n)
    end

    it 'compiles multiline fixed keys like the same attributes on one line' do
      single = '.item{data: {guid: value}, class: value}= value'

      expect(described_class.compile(haml)).not_to include('AttributeRenderer::DEFAULT.render')
      expect(render(haml, value: '<x>')).to eq(html)
      expect(render(haml, value: '<x>')).to eq(render(single, value: '<x>'))
    end

    it 'evaluates multiline values once in source order before sorting the output' do
      calls = []
      source = <<~HAML.chomp
        %a{title: (calls.push(1); "one"),
          data: {z: (calls.push(2); "two"), post_id: (calls.push(3); "three")}}
      HAML

      expect(described_class.compile(source)).not_to include('AttributeRenderer::DEFAULT.render')
      expect(render(source, calls:)).to eq(%(<a data-post-id="three" data-z="two" title="one"></a>\n))
      expect(calls).to eq([1, 2, 3])
    end

    it 'reports exceptions on the original Haml line of a multiline value' do
      template = Hamli::Template.new('show.haml') { "%p{a: 1,\n  b: missing}" }

      expect { template.render(Object.new) }.to raise_error(NameError) { |error|
        expect(error.backtrace.first).to include('show.haml:2')
      }
    end
  end

  context 'with multiline hash attributes that cannot be compiled as fixed keys' do
    it 'keeps runtime rendering for dynamic keys' do
      source = "%p{name => value,\n  class: other}"

      expect(described_class.compile(source)).to include('AttributeRenderer::DEFAULT.render')
      expect(render(source, name: 'k', value: '<x>', other: 'c')).to eq(%(<p class="c" k="&lt;x&gt;"></p>\n))
    end

    it 'keeps runtime rendering for a dynamic hash' do
      source = '%a{attributes}= value'

      expect(described_class.compile(source)).to include('AttributeRenderer::DEFAULT.render')
      expect(render(source, attributes: { href: 'h', title: '<t>' }, value: 'x')).to eq(%(<a href="h" title="&lt;t&gt;">x</a>\n))
    end

    it 'rejects an invalid multiline attribute name at render time' do
      source = "%p{'a b' => value,\n  class: other}"

      expect(described_class.compile(source)).to include('AttributeRenderer::DEFAULT.render')
      expect do
        render(source, value: 'x', other: 'c')
      end.to raise_error(ArgumentError, 'Invalid attribute name')
    end
  end

  context 'with overlapping nested and individual names' do
    let(:haml) do
      <<~HAML.chomp
        %a{data: {z: 1}, 'data-a': 2, aria: {z: 3}, 'aria-a': 4}
      HAML
    end

    let(:html) do
      <<~HTML
        <a aria-z="3" aria-a="4" data-z="1" data-a="2"></a>
      HTML
    end

    it 'keeps nested attributes before individual attributes with the same prefix' do
      expect(described_class.compile(haml)).not_to include('AttributeRenderer')
      expect(render(haml)).to eq(html)
    end
  end

  context 'with mixed HTML and hash attributes in both orders' do
    it 'merges HTML attributes before hash attributes in either source order' do
      hash = "{a: 3, class: 'a', id: 'a'}"
      html = "(a='1' class='b' id='b')"
      expected = %(<p a="3" class="b a" id="b_a"></p>\n)

      expect(render("%p#{hash}#{html}")).to eq(expected)
      expect(render("%p#{html}#{hash}")).to eq(expected)
    end
  end

  context 'with shorthand attributes and an object reference' do
    let(:haml) do
      <<~HAML.chomp
        %p.c#d{a: x, class: x, id: x}(a=y class=y id=y)[object]
      HAML
    end

    let(:html) do
      <<~HTML
        <p a="a" class="c b a record" id="d_b_a_record_4"></p>
      HTML
    end

    it 'merges dynamic attributes between shorthand and object references' do
      object = stub_const('Record', Struct.new(:id)).new(4)

      expect(render(haml, object:, x: 'a', y: 'b')).to eq(html)
    end
  end

  context 'with mixed attributes with side effects' do
    let(:haml) do
      <<~'HAML'.chomp
        %p{class: values.shift}(class="#{values.shift}")
      HAML
    end

    let(:html) do
      <<~HTML
        <p class="b a"></p>
      HTML
    end

    it 'evaluates hash and HTML values once in source order before merging' do
      values = %w[a b]

      expect(render(haml, values:)).to eq(html)
      expect(values).to be_empty
    end
  end

  context 'with nested and individual attributes with side effects' do
    let(:haml) do
      <<~HAML.chomp
        %a{'data-a': (calls << 1; '<&'), data: {z: (calls << 2; '"&')}}
      HAML
    end

    let(:html) do
      <<~HTML
        <a data-z="&quot;&amp;" data-a="&lt;&amp;"></a>
      HTML
    end

    it 'evaluates mixed attributes once in source order and escapes both values' do
      calls = []

      expect(render(haml, calls:)).to eq(html)
      expect(calls).to eq([1, 2])
    end
  end

  context 'with dynamic values between literals' do
    let(:haml) do
      <<~HAML.chomp
        %a{title: (calls << 1; "one"), tabindex: 0, href: (calls << 2; "two")}
      HAML
    end

    let(:html) do
      <<~HTML
        <a href="two" tabindex="0" title="one"></a>
      HTML
    end

    it 'evaluates dynamic values once in source order among literals' do
      calls = []

      expect(render(haml, calls:)).to eq(html)
      expect(calls).to eq([1, 2])
    end
  end

  context 'with dynamic booleans' do
    let(:haml) do
      <<~HAML.chomp
        %div{attributes}
      HAML
    end

    let(:html) do
      <<~HTML
        <div custom="true" nomodule="true" pubdate scoped seamless sortable truespeed typemustmatch></div>
      HTML
    end

    it 'minimizes true boolean attributes from a dynamic hash' do
      attributes = %i[custom nomodule pubdate scoped seamless sortable truespeed typemustmatch].to_h { |name| [name, true] }

      expect(render(haml, attributes: attributes)).to eq(html)
    end
  end

  context 'with literal booleans in XHTML' do
    let(:haml) do
      <<~HAML.chomp
        %input(disabled)
      HAML
    end

    let(:html) do
      <<~HTML
        <input disabled="disabled" />
      HTML
    end

    it 'uses the configured format for literal booleans' do
      template = Hamli::Template.new(format: :xhtml) { haml }

      expect(template.render).to eq(html)
    end
  end

  context 'with dynamic booleans with side effects' do
    let(:haml) do
      <<~HAML.chomp
        %input{disabled: values.shift, checked: values.shift, hidden: values.shift, autofocus: values.shift}
      HAML
    end

    let(:html) do
      <<~HTML
        <input autofocus checked="&lt;&amp;&quot;">
      HTML
    end

    it 'evaluates dynamic boolean attributes once before sorting and escaping them' do
      values = [false, '<&"', nil, true]

      expect(render(haml, values:)).to eq(html)
      expect(values).to be_empty
    end
  end

  context 'with a dynamic boolean in XHTML' do
    let(:haml) do
      <<~HAML.chomp
        %input{checked: values.shift}
      HAML
    end

    let(:html) do
      <<~HTML
        <input checked='checked' />
      HTML
    end

    it 'expands a single dynamic boolean in XHTML' do
      template = Hamli::Template.new(format: :xhtml, attr_quote: "'") { haml }
      values = [true, false]

      expect(template.render(Object.new, values:)).to eq(html)
      expect(values).to eq([false])
    end
  end

  context 'with an RDFa doctype' do
    let(:haml) do
      <<~HAML.chomp
        !!! RDFa
      HAML
    end

    let(:html) do
      <<~HTML
        <!DOCTYPE html PUBLIC "-//W3C//DTD XHTML+RDFa 1.0//EN" "http://www.w3.org/MarkUp/DTD/xhtml-rdfa-1.dtd">
      HTML
    end

    it 'renders the XHTML+RDFa doctype in XHTML' do
      template = Hamli::Template.new(format: :xhtml) { haml }

      expect(template.render).to eq(html)
    end

    it 'renders the XHTML+RDFa doctype in the default and HTML4 formats' do
      expect(render(haml)).to eq(html)
      expect(Hamli::Template.new(format: :html4) { haml }.render).to eq(html)
    end
  end

  context 'with doctypes in XHTML' do
    let(:examples) do
      {
        '!!!' => '<!DOCTYPE html PUBLIC "-//W3C//DTD XHTML 1.0 Transitional//EN" "http://www.w3.org/TR/xhtml1/DTD/xhtml1-transitional.dtd">',
        '!!! 5' => '<!DOCTYPE html>',
        '!!! Strict' => '<!DOCTYPE html PUBLIC "-//W3C//DTD XHTML 1.0 Strict//EN" "http://www.w3.org/TR/xhtml1/DTD/xhtml1-strict.dtd">',
        '!!! Frameset' => '<!DOCTYPE html PUBLIC "-//W3C//DTD XHTML 1.0 Frameset//EN" "http://www.w3.org/TR/xhtml1/DTD/xhtml1-frameset.dtd">',
        '!!! Transitional' => '<!DOCTYPE html PUBLIC "-//W3C//DTD XHTML 1.0 Transitional//EN" "http://www.w3.org/TR/xhtml1/DTD/xhtml1-transitional.dtd">',
        '!!! 1.1' => '<!DOCTYPE html PUBLIC "-//W3C//DTD XHTML 1.1//EN" "http://www.w3.org/TR/xhtml11/DTD/xhtml11.dtd">',
        '!!! Basic' => '<!DOCTYPE html PUBLIC "-//W3C//DTD XHTML Basic 1.1//EN" "http://www.w3.org/TR/xhtml-basic/xhtml-basic11.dtd">',
        '!!! Mobile' => '<!DOCTYPE html PUBLIC "-//WAPFORUM//DTD XHTML Mobile 1.2//EN" "http://www.openmobilealliance.org/tech/DTD/xhtml-mobile12.dtd">'
      }
    end

    it 'renders each XHTML doctype' do
      examples.each do |haml, html|
        expect(Hamli::Template.new(format: :xhtml) { haml }.render).to eq("#{html}\n")
      end
    end

    it 'renders the XML declaration before the doctype' do
      haml = "!!! XML\n!!!"
      html = <<~HTML
        <?xml version='1.0' encoding='utf-8' ?>
        <!DOCTYPE html PUBLIC "-//W3C//DTD XHTML 1.0 Transitional//EN" "http://www.w3.org/TR/xhtml1/DTD/xhtml1-transitional.dtd">
      HTML

      expect(Hamli::Template.new(format: :xhtml) { haml }.render).to eq(html)
    end

    it 'renders utf-8 in the XML declaration even when an encoding is specified' do
      html = <<~HTML
        <?xml version='1.0' encoding='utf-8' ?>
      HTML

      expect(Hamli::Template.new(format: :xhtml) { '!!! XML iso-8859-1' }.render).to eq(html)
      expect(Hamli::Template.new(format: :xhtml) { '!!! XML UTF-8' }.render).to eq(html)
    end
  end

  context 'with doctypes in HTML4' do
    let(:examples) do
      {
        '!!!' => '<!DOCTYPE html PUBLIC "-//W3C//DTD HTML 4.01 Transitional//EN" "http://www.w3.org/TR/html4/loose.dtd">',
        '!!! 5' => '<!DOCTYPE html PUBLIC "-//W3C//DTD HTML 4.01 Transitional//EN" "http://www.w3.org/TR/html4/loose.dtd">',
        '!!! Strict' => '<!DOCTYPE html PUBLIC "-//W3C//DTD HTML 4.01//EN" "http://www.w3.org/TR/html4/strict.dtd">',
        '!!! Frameset' => '<!DOCTYPE html PUBLIC "-//W3C//DTD HTML 4.01 Frameset//EN" "http://www.w3.org/TR/html4/frameset.dtd">',
        '!!! Transitional' => '<!DOCTYPE html PUBLIC "-//W3C//DTD HTML 4.01 Transitional//EN" "http://www.w3.org/TR/html4/loose.dtd">'
      }
    end

    it 'renders each HTML4 doctype' do
      examples.each do |haml, html|
        expect(Hamli::Template.new(format: :html4) { haml }.render).to eq("#{html}\n")
      end
    end

    it 'does not render the XML declaration' do
      expect(Hamli::Template.new(format: :html4) { '!!! XML' }.render).to eq('')
      expect(Hamli::Template.new(format: :html5) { '!!! XML' }.render).to eq('')
      expect(render('!!! XML')).to eq('')
    end

    it 'does not render the XML declaration when an encoding is specified' do
      expect(Hamli::Template.new(format: :html4) { '!!! XML iso-8859-1' }.render).to eq('')
      expect(Hamli::Template.new(format: :html5) { '!!! XML iso-8859-1' }.render).to eq('')
      expect(render('!!! XML iso-8859-1')).to eq('')
    end
  end

  context 'with an autoclose pattern' do
    it 'renders a tag matching a regular expression as an empty element' do
      template = Hamli::Template.new(autoclose: [/\Awidget/]) { '%widget-box' }

      expect(template.render).to eq("<widget-box>\n")
    end

    it 'renders a tag matching neither a string nor a regular expression with a closing tag' do
      template = Hamli::Template.new(autoclose: ['widget', /\Awidget/]) { '%gadget' }

      expect(template.render).to eq("<gadget></gadget>\n")
    end

    it 'renders a matching tag with content with a closing tag' do
      template = Hamli::Template.new(autoclose: ['widget']) { "%widget\n  hi" }

      expect(template.render).to eq("<widget>\nhi\n</widget>\n")
    end

    it 'replaces the default empty elements' do
      template = Hamli::Template.new(autoclose: ['widget']) { '%br' }

      expect(template.render).to eq("<br></br>\n")
    end

    it 'renders a matching tag as an empty element in XHTML' do
      template = Hamli::Template.new(autoclose: ['widget'], format: :xhtml) { '%widget' }

      expect(template.render).to eq("<widget />\n")
    end
  end

  context 'with an unknown doctype' do
    let(:haml) do
      <<~HAML.chomp
        !!! Unknown
      HAML
    end

    it 'rejects the unknown doctype' do
      expect { Hamli::Template.new(format: :xhtml) { haml } }.to raise_error(ArgumentError, 'Invalid doctype unknown')
    end
  end

  context 'with array values in multiple attributes' do
    let(:haml) do
      <<~HAML.chomp
        %p{title: name, id: identifier, class: classes}
      HAML
    end

    let(:html) do
      <<~HTML
        <p class="c d" id="a_b" title="&lt;&amp;"></p>
      HTML
    end

    it 'keeps array values intact for multiple attributes' do
      expect(render(haml, name: '<&', identifier: %w[a b], classes: %w[c d])).to eq(html)
    end
  end

  context 'with multiple attribute hashes' do
    let(:haml) do
      <<~HAML.chomp
        .card#top{title: values.shift, class: values.shift, id: values.shift}
      HAML
    end

    let(:html) do
      <<~HTML
        <div class="card wide" id="top_item" title="title"></div>
      HTML
    end

    it 'merges shorthand classes and ids with multiple hash attributes in source evaluation order' do
      values = %w[title wide item]

      expect(render(haml, values:)).to eq(html)
    end
  end

  context 'with nested data and computed classes' do
    let(:haml) do
      <<~HAML.chomp
        %li.row{data: {item_id: values.shift}, class: values.shift}
      HAML
    end

    let(:html) do
      <<~HTML
        <li class="row odd&amp;" data-item-id="&lt;&amp;"></li>
      HTML
    end

    it 'evaluates nested data before merging and escaping shorthand classes' do
      values = ['<&', 'odd&']

      expect(render(haml, values:)).to eq(html)
      expect(values).to be_empty
    end
  end

  context 'with repeated class names' do
    let(:haml) do
      <<~HAML.chomp
        .row{class: value}
      HAML
    end

    it 'deduplicates shorthand classes and splits computed class lists' do
      expect(render(haml, value: 'row')).to eq(%(<div class="row"></div>\n))
      expect(render(haml, value: ['a row', nil, ['b a']])).to eq(%(<div class="row a b"></div>\n))
    end
  end

  context 'when reusing attribute renderers' do
    let(:renderer) do
      Hamli::AttributeRenderer::DEFAULT
    end

    let(:data) do
      hash = { child: { id: 2 } }
      hash[:child][:parent] = hash
      hash
    end

    def pause_traversal(main_fiber)
      allow(data).to receive(:each).and_wrap_original do |method, &block|
        Fiber.yield unless Fiber.current == main_fiber
        method.call(&block)
      end
    end

    it 'keeps cycle detection local to each concurrent render' do
      main_fiber = Fiber.current
      pause_traversal(main_fiber)
      rendering = Fiber.new { renderer.render(data: data) }
      rendering.resume
      expect([renderer.render(data: data), rendering.resume]).to eq([' data-child-id="2"'] * 2)
    end

    it 'renders the same hash after an exception during traversal' do
      allow(data).to receive(:each).and_raise('interrupted')
      expect { renderer.render(data: data) }.to raise_error(RuntimeError, 'interrupted')
      allow(data).to receive(:each).and_call_original
      expect(renderer.render(data: data)).to eq(' data-child-id="2"')
    end

    context 'with custom settings' do
      let(:source) do
        "- items.each do |attributes|\n  %a{attributes}= _hamli_renderer"
      end

      let(:options) do
        { attr_quote: "'", escape_attrs: false, format: :xhtml }
      end

      it 'initializes the renderer before the loop' do
        code = described_class.compile(source, **options)
        expect(code.index('AttributeRenderer.new')).to be < code.rindex('items.each')
      end

      it 'preserves the settings and template locals across iterations' do
        template = Hamli::Template.new(**options) { source }
        items = [{ disabled: true, title: '&' }, { title: 'second' }]
        expect(template.render(Object.new, items: items, _hamli_renderer: 'x'))
          .to eq("<a disabled='disabled' title='&'>x</a>\n<a title='second'>x</a>\n")
      end
    end
  end

  context 'with recursive data' do
    let(:haml) do
      <<~HAML.chomp
        %p{data: data}
      HAML
    end

    let(:html) do
      <<~HTML
        <p data-item-id="42"></p>
      HTML
    end

    it 'handles recursive data attributes' do
      data = { item_id: 42 }
      data[:self] = data

      expect(render(haml, data:)).to eq(html)
    end
  end

  context 'with an unsafe attribute name' do
    let(:haml) do
      <<~HAML.chomp
        %p{attributes}
      HAML
    end

    it 'rejects unsafe attribute names even after a hash' do
      expect { render(haml, attributes: { '#foo bar' => 'x' }) }.to raise_error(ArgumentError)
    end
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

    let(:locals) do
      { attributes: { title: '<"&'.html_safe } }
    end

    it_behaves_like 'a compiled template'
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

    let(:locals) do
      { value: '<"&'.html_safe }
    end

    it_behaves_like 'a compiled template'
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

    let(:locals) do
      { value: '<"&'.html_safe }
    end

    it_behaves_like 'a compiled template'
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

    let(:locals) do
      { value: '<"&'.html_safe }
    end

    it_behaves_like 'a compiled template'
  end

  context 'with a dynamic attribute key' do
    let(:haml) do
      "%div{ k => 'lager'.b }"
    end

    ['title'.b, '名前', '名前'.b, '🍺', '🍺'.b].each do |key|
      it "renders #{key.inspect} without changing the key" do
        expect(render(haml, k: key.freeze)).to eq(%(<div #{key}="lager"></div>\n))
      end
    end

    ["\xFF".b, '名前 x'.b, '名前='.b, "名前\u0080".b, "名前\uFFFF".b].each do |key|
      it "rejects #{key.inspect}" do
        expect { render(haml, k: key) }.to raise_error(ArgumentError, 'Invalid attribute name')
      end
    end
  end

  context 'with the dynamic attribute name "foo bar"' do
    let(:haml) do
      <<~HAML.chomp
        %p{attributes}
      HAML
    end

    it 'rejects the dynamic attribute name "foo bar"' do
      expect { render(haml, attributes: { 'foo bar' => 'x' }) }.to raise_error(ArgumentError, 'Invalid attribute name')
    end
  end

  context 'with the dynamic attribute name "foo\\"bar"' do
    let(:haml) do
      <<~HAML.chomp
        %p{attributes}
      HAML
    end

    it 'rejects the dynamic attribute name "foo\\"bar"' do
      expect { render(haml, attributes: { 'foo"bar' => 'x' }) }.to raise_error(ArgumentError, 'Invalid attribute name')
    end
  end

  context 'with the dynamic attribute name "foo\'bar"' do
    let(:haml) do
      <<~HAML.chomp
        %p{attributes}
      HAML
    end

    it 'rejects the dynamic attribute name "foo\'bar"' do
      expect { render(haml, attributes: { "foo'bar" => 'x' }) }.to raise_error(ArgumentError, 'Invalid attribute name')
    end
  end

  context 'with the dynamic attribute name "foo=bar"' do
    let(:haml) do
      <<~HAML.chomp
        %p{attributes}
      HAML
    end

    it 'rejects the dynamic attribute name "foo=bar"' do
      expect { render(haml, attributes: { 'foo=bar' => 'x' }) }.to raise_error(ArgumentError, 'Invalid attribute name')
    end
  end

  context 'with the dynamic attribute name "foo/bar"' do
    let(:haml) do
      <<~HAML.chomp
        %p{attributes}
      HAML
    end

    it 'rejects the dynamic attribute name "foo/bar"' do
      expect { render(haml, attributes: { 'foo/bar' => 'x' }) }.to raise_error(ArgumentError, 'Invalid attribute name')
    end
  end

  context 'with a nested aria key named "foo bar"' do
    let(:haml) do
      '%p{aria: attributes}'
    end

    it 'rejects the nested aria attribute name "foo bar"' do
      expect { render(haml, attributes: { 'foo bar' => 'x' }) }
        .to raise_error(ArgumentError, 'Invalid attribute name')
    end
  end

  context 'with a nested data key named "foo bar"' do
    let(:haml) do
      '%p{data: attributes}'
    end

    it 'rejects the nested data attribute name "foo bar"' do
      expect { render(haml, attributes: { 'foo bar' => 'x' }) }
        .to raise_error(ArgumentError, 'Invalid attribute name')
    end
  end

  context 'with a nested aria key named "foo\\"bar"' do
    let(:haml) do
      '%p{aria: attributes}'
    end

    it 'rejects the nested aria attribute name "foo\\"bar"' do
      expect { render(haml, attributes: { 'foo"bar' => 'x' }) }
        .to raise_error(ArgumentError, 'Invalid attribute name')
    end
  end

  context 'with a nested data key named "foo\\"bar"' do
    let(:haml) do
      '%p{data: attributes}'
    end

    it 'rejects the nested data attribute name "foo\\"bar"' do
      expect { render(haml, attributes: { 'foo"bar' => 'x' }) }
        .to raise_error(ArgumentError, 'Invalid attribute name')
    end
  end

  context 'with a nested aria key named "foo\'bar"' do
    let(:haml) do
      '%p{aria: attributes}'
    end

    it 'rejects the nested aria attribute name "foo\'bar"' do
      expect { render(haml, attributes: { "foo'bar" => 'x' }) }
        .to raise_error(ArgumentError, 'Invalid attribute name')
    end
  end

  context 'with a nested data key named "foo\'bar"' do
    let(:haml) do
      '%p{data: attributes}'
    end

    it 'rejects the nested data attribute name "foo\'bar"' do
      expect { render(haml, attributes: { "foo'bar" => 'x' }) }
        .to raise_error(ArgumentError, 'Invalid attribute name')
    end
  end

  context 'with a nested aria key named "foo=bar"' do
    let(:haml) do
      '%p{aria: attributes}'
    end

    it 'rejects the nested aria attribute name "foo=bar"' do
      expect { render(haml, attributes: { 'foo=bar' => 'x' }) }
        .to raise_error(ArgumentError, 'Invalid attribute name')
    end
  end

  context 'with a nested data key named "foo=bar"' do
    let(:haml) do
      '%p{data: attributes}'
    end

    it 'rejects the nested data attribute name "foo=bar"' do
      expect { render(haml, attributes: { 'foo=bar' => 'x' }) }
        .to raise_error(ArgumentError, 'Invalid attribute name')
    end
  end

  context 'with a nested aria key named "foo/bar"' do
    let(:haml) do
      '%p{aria: attributes}'
    end

    it 'rejects the nested aria attribute name "foo/bar"' do
      expect { render(haml, attributes: { 'foo/bar' => 'x' }) }
        .to raise_error(ArgumentError, 'Invalid attribute name')
    end
  end

  context 'with a nested data key named "foo/bar"' do
    let(:haml) do
      '%p{data: attributes}'
    end

    it 'rejects the nested data attribute name "foo/bar"' do
      expect { render(haml, attributes: { 'foo/bar' => 'x' }) }
        .to raise_error(ArgumentError, 'Invalid attribute name')
    end
  end

  context 'with nil attributes' do
    let(:haml) do
      <<~HAML.chomp
        %div{attributes}
      HAML
    end

    it 'rejects nil attribute groups' do
      expect { render(haml, attributes: nil) }.to raise_error(ArgumentError, /attributes/)
    end
  end

  context 'with unsupported dynamic attributes' do
    let(:haml) do
      <<~HAML.chomp
        %br
        %p{**attrs}
      HAML
    end

    it 'locates unsupported attributes discovered during rendering' do
      expect { render(haml, attrs: { title: { foo: 1 } }) }.to raise_error(Hamli::UnsupportedFeatureError) do |error|
        expect(error.location.slice).to eq('{**attrs}')
        expect(error.line).to eq(2)
      end
    end
  end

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

    let(:locals) do
      { html: '<b>&</b>'.html_safe }
    end

    it_behaves_like 'a compiled template'
  end

  context 'with HTML escaping disabled' do
    let(:haml) do
      <<~'HAML'.chomp
        = "<#{value}>"
      HAML
    end

    let(:html) do
      <<~HTML
        <&>
      HTML
    end

    it 'does not escape interpolated strings when escape_html is false' do
      expect(Hamli::Template.new(escape_html: false) { haml }.render(Object.new, value: '&')).to eq(html)
    end
  end

  context 'with capture disabled' do
    let(:haml) do
      <<~HAML.chomp
        = 3.times do |i|
          = i
      HAML
    end

    let(:html) do
      <<~HTML.chomp
        0
        1
        2
        3
      HTML
    end

    it 'renders each iteration before the return value when capture is disabled' do
      template = Hamli::Template.new(disable_capture: true) { haml }

      expect(template.render).to eq(html)
    end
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

    let(:locals) do
      { tapper: ->(&block) { block.call }, value: 'two' }
    end

    it_behaves_like 'a compiled template'
  end

  context 'with nested output blocks' do
    let(:haml) do
      <<~HAML.chomp
        != wrap.call do
          a
          != wrap.call do
            b
          c
      HAML
    end

    let(:html) do
      <<~HTML.chomp
        [a
        [b
        ]c
        ]
      HTML
    end

    it 'separates the buffers of nested output blocks' do
      wrap = ->(&block) { "[#{block.call}]" }

      expect(render(haml, wrap:)).to eq(html)
    end
  end

  context 'with a code element' do
    let(:haml) do
      <<~HAML.chomp
        !~ html
      HAML
    end

    let(:html) do
      <<~HTML
        <code>a&#x000A;b</code>
      HTML
    end

    it 'preserves newlines inside code in unescaped preserve output' do
      input_html = "<code>a\nb</code>"
      template = Hamli::Template.new { haml }

      expect(template.render(Object.new, html: input_html)).to eq(html)
      expect(Hamli::Preserver.find_and_preserve(input_html, Hamli::Preserver::DEFAULT_TAGS))
        .to eq('<code>a&#x000A;b</code>')
    end
  end

  context 'with a code element and escape_html disabled' do
    let(:haml) do
      <<~HAML.chomp
        ~ html
      HAML
    end

    let(:html) do
      <<~HTML
        <code>a&#x000A;b</code>
      HTML
    end

    it 'preserves newlines inside code when escape_html is false' do
      expect(Hamli::Template.new(escape_html: false) { haml }.render(Object.new, html: "<code>a\nb</code>"))
        .to eq(html)
    end
  end

  context 'with a code element and default escaping' do
    let(:haml) do
      <<~HAML.chomp
        ~ html
      HAML
    end

    let(:html) do
      <<~HTML
        &lt;code&gt;a
        b&lt;/code&gt;
      HTML
    end

    it 'escapes multiline code when escape_html is true' do
      expect(render(haml, html: "<code>a\nb</code>")).to eq(html)
    end
  end

  context 'with a non-preserved tag in unescaped preserve output' do
    let(:haml) do
      <<~HAML.chomp
        !~ html
      HAML
    end

    let(:html) do
      <<~HTML
        <b>a
        b</b>
      HTML
    end

    it 'leaves newlines inside tags outside the preserve list unchanged' do
      expect(render(haml, html: "<b>a\nb</b>")).to eq(html)
    end
  end

  context 'with unescaped preformatted output' do
    let(:haml) do
      <<~HAML.chomp
        !~ html
      HAML
    end

    let(:html) do
      <<~HTML
        <pre>&#x000A;  a&#x000A;</pre>
        <textarea rows="2">b&#x000A;  c</textarea>
      HTML
    end

    it 'removes only the final newline inside pre and textarea in unescaped preserve output' do
      input_html = "<pre>\n  a\n\n</pre>\n<textarea rows=\"2\">b\r\n  c\r\n</textarea>"

      expect(render(haml, html: input_html)).to eq(html)
    end
  end

  context 'with a !~ block inside a tag' do
    let(:haml) do
      "%p!~ helper do\n  child"
    end

    it 'rejects !~ blocks on the same line as a tag' do
      expect { described_class.compile(haml) }.to raise_error(Hamli::UnsupportedFeatureError)
    end
  end

  context 'with a &~ block inside a tag' do
    let(:haml) do
      "%p&~ helper do\n  child"
    end

    it 'rejects &~ blocks on the same line as a tag' do
      expect { described_class.compile(haml) }.to raise_error(Hamli::UnsupportedFeatureError)
    end
  end

  context 'with a ~ block inside a tag' do
    let(:haml) do
      "%p~ helper do\n  child"
    end

    it 'rejects ~ blocks on the same line as a tag' do
      expect { described_class.compile(haml) }.to raise_error(Hamli::UnsupportedFeatureError)
    end
  end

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

    it_behaves_like 'a compiled template'
  end

  context 'with an HTML comment after a conditional' do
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
  end

  context 'with unbalanced brackets inside a Ruby expression' do
    it 'raises a Ruby syntax error for an unclosed parenthesis in an attribute hash' do
      expect { render("%p{title: ('note'}") }.to raise_error(SyntaxError)
    end

    it 'raises a Ruby syntax error for an unclosed bracket in an attribute hash' do
      expect { render("%p{title: ['note'}") }.to raise_error(SyntaxError)
    end

    it 'raises a Ruby syntax error for mismatched brackets in an attribute hash' do
      expect { render("%p{title: ['note')}") }.to raise_error(SyntaxError)
    end

    it 'raises a Ruby syntax error for an unclosed bracket in an output expression' do
      expect { render('= [1, 2') }.to raise_error(SyntaxError)
    end

    it 'raises a Ruby syntax error for an unclosed parenthesis in a control line' do
      expect { render("- if (true\n  %p note") }.to raise_error(SyntaxError)
    end
  end

  context 'with an HTML comment between branches' do
    let(:haml) do
      <<~HAML.chomp
        - case 1
          - when 1
            one
          / note
          - when 2
            two
      HAML
    end

    it 'reports the HTML comment between nested when branches' do
      expect { render(haml) }.to raise_error(Hamli::UnsupportedFeatureError) do |error|
        expect(error.line).to eq(4)
      end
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

    let(:locals) do
      { name: '<&' }
    end

    it_behaves_like 'a compiled template'
  end

  context 'with children of an inline comment' do
    let(:haml) do
      <<~HAML.chomp
        / note

          %p text
      HAML
    end

    it 'reports content nested under an inline HTML comment' do
      expect { render(haml) }.to raise_error(ArgumentError, /Line 3: unexpected indentation/)
    end
  end

  context 'with a comment between if and else' do
    let(:haml) do
      <<~HAML.chomp
        - if ok
          yes
        -# note
        - else
          no
      HAML
    end

    it 'joins if and else across a Haml comment' do
      expect(render(haml, ok: true)).to eq("yes\n")
      expect(render(haml, ok: false)).to eq("no\n")
    end
  end

  context 'with a multiline comment between branches' do
    let(:haml) do
      <<~HAML.chomp
        - if ok
          yes
        -# note
          hidden
        -# more
        - else
          no
      HAML
    end

    it 'keeps multiline Haml comments in the tree when compiling adjacent branches' do
      result = described_class.parse(haml)
      allow(described_class).to receive(:parse).with(haml).and_return(result)

      described_class.compile(haml)

      expect(result.document.body[1]).to be_a(Hamli::HamlCommentNode).and have_attributes(location: have_attributes(slice: "-# note\n  hidden", start_line: 3, end_line: 4))
    end
  end

  context 'with consecutive comments between branches' do
    let(:haml) do
      <<~HAML.chomp
        - if ok
          yes
        -# note
          hidden
        -# more
        - else
          no
      HAML
    end

    it 'skips consecutive and multiline Haml comments between branches' do
      expect(render(haml, ok: true)).to eq("yes\n")
      expect(render(haml, ok: false)).to eq("no\n")
    end
  end

  context 'with comments between nested when branches' do
    let(:haml) do
      <<~HAML.chomp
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
    end

    it 'joins nested when branches across Haml comments' do
      expect(render(haml, value: 1)).to eq("one\n")
      expect(render(haml, value: 2)).to eq("two\n")
      expect(render(haml, value: 3)).to eq("other\n")
    end
  end

  context 'with adjacent JavaScript expressions' do
    let(:haml) do
      <<~'HAML'.chomp
        :javascript
          show(#{name}#{ { key: "}}}" }.fetch(:key) }#{__LINE__});
          show(#{name});
      HAML
    end

    let(:html) do
      <<~HTML
        <script>
          show(<&}}}2);
          show(<&);
        </script>
      HTML
    end

    it 'keeps adjacent JavaScript expressions separate across nested and quoted braces' do
      expect(Hamli::Template.new { haml }.render(Object.new, name: '<&')).to eq(html)
    end
  end

  context 'with interpolated text and LF line endings' do
    let(:haml) do
      <<~'HAML'.chomp
        :plain
          hello
          line #{__LINE__}
      HAML
    end

    let(:html) do
      "hello\nline 3\n\n"
    end

    it_behaves_like 'a compiled template'
  end

  context 'with Ruby assignments and CRLF line endings' do
    let(:haml) do
      <<~HAML.chomp.gsub("\n", "\r\n")
        :ruby
          x = 42
          line = __LINE__
        = x
        = line
        = __LINE__
      HAML
    end

    let(:html) do
      <<~HTML
        42
        3
        6
      HTML
    end

    it_behaves_like 'a compiled template'
  end

  context 'with plain text and CRLF line endings' do
    let(:haml) do
      ":plain\r\n  hello"
    end

    let(:html) do
      <<~HTML
        hello
      HTML
    end

    it_behaves_like 'a compiled template'
  end

  context 'with interpolated text and CRLF line endings' do
    let(:haml) do
      <<~'HAML'.chomp.gsub("\n", "\r\n")
        :plain
          hello
          line #{__LINE__}
      HAML
    end

    let(:html) do
      "hello\nline 3\n\n"
    end

    it_behaves_like 'a compiled template'
  end

  context 'with multiline plain text and CRLF line endings' do
    let(:haml) do
      <<~'HAML'.chomp.gsub("\n", "\r\n")
        :plain
          a#{1 +
            __LINE__}b
        = __LINE__
      HAML
    end

    let(:html) do
      <<~HTML
        a4b

        4
      HTML
    end

    it_behaves_like 'a compiled template'
  end

  context 'with multiline Markdown and CRLF line endings' do
    let(:haml) do
      <<~'HAML'.chomp.gsub("\n", "\r\n")
        :markdown
          hello
          line #{1 +
            __LINE__}
      HAML
    end

    let(:html) do
      "<p>hello\nline 5</p>\n\n"
    end

    it_behaves_like 'a compiled template'
  end

  context 'with Ruby assignments and CR line endings' do
    let(:haml) do
      <<~HAML.chomp.gsub("\n", "\r")
        :ruby
          x = 42
          line = __LINE__
        = x
        = line
        = __LINE__
      HAML
    end

    let(:html) do
      <<~HTML
        42
        3
        6
      HTML
    end

    it_behaves_like 'a compiled template'
  end

  context 'with plain text and CR line endings' do
    let(:haml) do
      ":plain\r  hello"
    end

    let(:html) do
      <<~HTML
        hello
      HTML
    end

    it_behaves_like 'a compiled template'
  end

  context 'with interpolated text and CR line endings' do
    let(:haml) do
      <<~'HAML'.chomp.gsub("\n", "\r")
        :plain
          hello
          line #{__LINE__}
      HAML
    end

    let(:html) do
      "hello\nline 3\n\n"
    end

    it_behaves_like 'a compiled template'
  end

  context 'with multiline plain text and CR line endings' do
    let(:haml) do
      <<~'HAML'.chomp.gsub("\n", "\r")
        :plain
          a#{1 +
            __LINE__}b
        = __LINE__
      HAML
    end

    let(:html) do
      <<~HTML
        a4b

        4
      HTML
    end

    it_behaves_like 'a compiled template'
  end

  context 'with multiline Markdown and CR line endings' do
    let(:haml) do
      <<~'HAML'.chomp.gsub("\n", "\r")
        :markdown
          hello
          line #{1 +
            __LINE__}
      HAML
    end

    let(:html) do
      "<p>hello\nline 5</p>\n\n"
    end

    it_behaves_like 'a compiled template'
  end

  context 'with static and dynamic escaped filters' do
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
  end

  context 'with ERB with and without a blank line' do
    it 'keeps ERB line numbers with and without skipped blank lines' do
      lines = [":erb\n  <%= __LINE__ %>", ":erb\n\n  <%= __LINE__ %>"].map do |source|
        Hamli::Template.new { source }.render.to_i
      end
      expect(lines.last - lines.first).to eq(1)
    end
  end

  context 'with ERB referencing the surrounding scope' do
    let(:haml) do
      <<~HAML.chomp
        - name = user.upcase
        :erb
          <p><%= greet(name) %> <%= @prefix %></p>
      HAML
    end

    let(:html) do
      <<~HTML
        <p>Hi ADA Hello</p>

      HTML
    end

    it 'uses template locals, Haml assignments and the receiver inside ERB' do
      scope = Object.new
      scope.instance_variable_set(:@prefix, 'Hello')
      scope.define_singleton_method(:greet) { |name| "Hi #{name}" }
      expect(Hamli::Template.new { haml }.render(scope, user: 'Ada')).to eq(html)
    end
  end

  context 'with Haml interpolation inside ERB' do
    let(:haml) do
      <<~'HAML'.chomp
        = value
        :erb
          #{missing} <%= value %>
        = value
      HAML
    end

    let(:html) do
      <<~'HTML'
        &lt;b&gt;
        #{missing} <b>

        &lt;b&gt;
      HTML
    end

    it 'keeps Haml interpolation literal and escapes only the surrounding Haml expressions' do
      expect(Hamli::Template.new { haml }.render(Object.new, value: '<b>')).to eq(html)
    end
  end

  context 'with no ERB engine' do
    let(:haml) do
      <<~HAML.chomp
        :erb
      HAML
    end

    it 'names the optional gems when no ERB engine is available' do
      allow(Tilt).to receive(:[]).with('t.erb').and_raise(LoadError)

      expect { described_class.compile(haml) }.to raise_error(LoadError, /tilt and erb/)
    end
  end

  context 'with an ERB runtime error' do
    let(:haml) do
      <<~HAML.chomp
        :erb
          <%= raise 'boom' %>
      HAML
    end

    it 'raises ERB errors at render time, not compile time' do
      expect { described_class.compile(haml) }.not_to raise_error
      expect { Hamli::Template.new { haml }.render }.to raise_error(RuntimeError, 'boom')
    end
  end

  context 'with dynamic Markdown' do
    let(:haml) do
      <<~'HAML'.chomp
        :markdown
          Hello, #{name}!
      HAML
    end

    it 'converts the interpolated body on each render' do
      template = Hamli::Template.new { haml }

      expect(template.render(Object.new, name: '**Ruby**')).to eq("<p>Hello, <strong>Ruby</strong>!</p>\n\n")
      expect(template.render(Object.new, name: 'Haml')).to eq("<p>Hello, Haml!</p>\n\n")
    end
  end

  context 'with no Markdown engine' do
    let(:haml) do
      <<~HAML.chomp
        :markdown
      HAML
    end

    it 'names the optional gems when no Markdown engine is available' do
      allow(Tilt).to receive(:[]).with('t.markdown').and_raise(LoadError)

      expect { described_class.compile(haml) }.to raise_error(LoadError, /tilt and redcarpet/)
    end
  end

  context 'with literal Markdown' do
    let(:haml) do
      <<~HAML.chomp
        :markdown
          # Haml
      HAML
    end

    it 'compiles a Markdown filter without interpolation to static HTML' do
      expect(described_class.compile(haml)).not_to include('render_with_tilt')
    end
  end

  context 'with interpolated Markdown' do
    let(:haml) do
      <<~'HAML'.chomp
        :markdown
          # #{name}
      HAML
    end

    it 'renders an interpolated Markdown filter at render time, not compile time' do
      allow(Tilt).to receive(:[]).with('t.markdown').and_raise(LoadError)
      compiled = described_class.compile(haml)
      scope = Struct.new(:name).new('Haml')
      expect(compiled).to include('render_with_tilt')
      expect { scope.instance_eval(compiled) }.to raise_error(LoadError, /tilt and redcarpet/)
    end
  end

  context 'with nested Sass' do
    let(:haml) do
      <<~HAML.chomp
        :sass
          .card
            a
              padding: 1px + 2px
      HAML
    end

    let(:html) do
      <<~HTML
        <style>
          .card a {
            padding: 3px; }
        </style>
      HTML
    end

    it 'compiles nested Sass to static CSS' do
      expect(described_class.compile(haml)).not_to include('render_with_tilt')
      expect(Hamli::Template.new { haml }.render).to eq(html)
    end
  end

  context 'with unescaped Ruby inside Sass' do
    let(:haml) do
      <<~'HAML'.chomp
        :sass
          .card
            content: "#{value}"
      HAML
    end

    it 'renders unescaped Ruby expressions in indented Sass' do
      expect(Hamli::Template.new { haml }.render(Object.new, value: '<&>'))
        .to eq("<style>\n  .card {\n    content: \"<&>\"; }\n</style>\n")
    end
  end

  context 'with nested SCSS before a sibling' do
    let(:haml) do
      "%head\r\n  :scss\r\n    $size: 3px;\r\n    a { padding: $size; }\r\n%p next"
    end

    let(:html) do
      <<~HTML
        <head>
        <style>
          a {
            padding: 3px; }
        </style>
        </head>
        <p>next</p>
      HTML
    end

    it_behaves_like 'a compiled template'
  end

  context 'with dynamic SCSS' do
    let(:haml) do
      <<~'HAML'.chomp
        :scss
          .#{name} { padding: #{size}px; }
      HAML
    end

    it 'evaluates SCSS expressions on every render' do
      template = Hamli::Template.new { haml }

      expect(template.render(Object.new, name: 'a', size: 1)).to eq("<style>\n  .a {\n    padding: 1px; }\n</style>\n")
      expect(template.render(Object.new, name: 'b', size: 2)).to eq("<style>\n  .b {\n    padding: 2px; }\n</style>\n")
    end
  end

  context 'with no Sass engine' do
    let(:haml) do
      <<~HAML.chomp
        :sass
      HAML
    end

    it 'names the optional dependencies when Tilt cannot load Sass' do
      allow(Tilt).to receive(:[]).with('t.sass').and_raise(LoadError)

      expect { described_class.compile(haml) }.to raise_error(LoadError, /tilt.*sass-embedded.*:sass/)
    end
  end

  context 'with dynamic :coffee' do
    let(:haml) do
      "%div\n  :coffee\n    alert '\#{value}:\#{__LINE__}'\n= __LINE__"
    end

    it 'interpolates unescaped values at render time and preserves line numbers' do
      template = Hamli::Template.new { haml }

      expect(template.render(Object.new, value: '<&>')).to eq("<div>\n<script>\n  (function() {\n    alert('<&>:3');\n  \n  }).call(this);\n</script>\n</div>\n4\n")
      expect(template.render(Object.new, value: 'hello')).to eq("<div>\n<script>\n  (function() {\n    alert('hello:3');\n  \n  }).call(this);\n</script>\n</div>\n4\n")
    end
  end

  context 'with no engine for coffee' do
    let(:haml) do
      ':coffee'
    end

    it 'names the optional gems when CoffeeScript is missing' do
      allow(Tilt).to receive(:[]).with('t.coffee').and_raise(LoadError)

      expect { described_class.compile(haml) }.to raise_error(LoadError, /tilt and coffee-script/)
    end
  end

  context 'with dynamic :coffeescript' do
    let(:haml) do
      "%div\n  :coffeescript\n    alert '\#{value}:\#{__LINE__}'\n= __LINE__"
    end

    it 'interpolates unescaped values at render time and preserves line numbers' do
      template = Hamli::Template.new { haml }

      expect(template.render(Object.new, value: '<&>')).to eq("<div>\n<script>\n  (function() {\n    alert('<&>:3');\n  \n  }).call(this);\n</script>\n</div>\n4\n")
      expect(template.render(Object.new, value: 'hello')).to eq("<div>\n<script>\n  (function() {\n    alert('hello:3');\n  \n  }).call(this);\n</script>\n</div>\n4\n")
    end
  end

  context 'with no engine for coffeescript' do
    let(:haml) do
      ':coffeescript'
    end

    it 'names the optional gems when CoffeeScript is missing' do
      allow(Tilt).to receive(:[]).with('t.coffee').and_raise(LoadError)

      expect { described_class.compile(haml) }.to raise_error(LoadError, /tilt and coffee-script/)
    end
  end

  context 'with no JavaScript runtime' do
    let(:haml) do
      <<~HAML.chomp
        :coffee
      HAML
    end

    it 'suggests a JavaScript runtime when ExecJS cannot find one' do
      require 'coffee_script'
      allow(CoffeeScript).to receive(:compile).and_raise(ExecJS::RuntimeUnavailable)

      expect { described_class.compile(haml) }.to raise_error(LoadError, /Node.js/)
    end
  end

  context 'with blank lines around interpolation' do
    let(:haml) do
      ":javascript\r\n  if (ok) {\r\n    log(\"名前\", \#{[1,\r\n      2].size}, \#{3});\r\n\r\n  }"
    end

    let(:html) do
      "<script>\n  if (ok) {\n    log(\"名前\", 2, 3);\n  \n  }\n</script>\n"
    end

    it_behaves_like 'a compiled template'
  end

  context 'with "#@@foo"' do
    let(:haml) do
      "\#@@foo"
    end

    let(:view) do
      Object.new.tap { |object| object.instance_variable_set(:@foo, '<IVAR>') }
    end

    it 'leaves "#@@foo" unchanged where Haml fails to compile' do
      expect(Hamli::Template.new { haml }.render(view)).to eq("<div id=\"@@foo\"></div>\n")
    end
  end

  context 'with "%p #@@foo"' do
    let(:haml) do
      "%p \#@@foo"
    end

    let(:view) do
      Object.new.tap { |object| object.instance_variable_set(:@foo, '<IVAR>') }
    end

    it 'leaves "%p #@@foo" unchanged where Haml fails to compile' do
      expect(Hamli::Template.new { haml }.render(view)).to eq("<p>\#@@foo</p>\n")
    end
  end

  context 'with "%p #$ 5"' do
    let(:haml) do
      "%p \#$ 5"
    end

    let(:view) do
      Object.new.tap { |object| object.instance_variable_set(:@foo, '<IVAR>') }
    end

    it 'leaves "%p #$ 5" unchanged where Haml fails to compile' do
      expect(Hamli::Template.new { haml }.render(view)).to eq("<p>\#$ 5</p>\n")
    end
  end

  context 'with "%p #@1"' do
    let(:haml) do
      "%p \#@1"
    end

    let(:view) do
      Object.new.tap { |object| object.instance_variable_set(:@foo, '<IVAR>') }
    end

    it 'leaves "%p #@1" unchanged where Haml fails to compile' do
      expect(Hamli::Template.new { haml }.render(view)).to eq("<p>\#@1</p>\n")
    end
  end

  context 'with "%p #$1a"' do
    let(:haml) do
      "%p \#$1a"
    end

    let(:view) do
      Object.new.tap { |object| object.instance_variable_set(:@foo, '<IVAR>') }
    end

    it 'leaves "%p #$1a" unchanged where Haml fails to compile' do
      expect(Hamli::Template.new { haml }.render(view)).to eq("<p>\#$1a</p>\n")
    end
  end

  context 'with the suffix " 本文" and LF line endings' do
    let(:haml) do
      ['%p{title: "日", |', '  id: "本"} 本文 |', '%q 後'].join("\n")
    end

    it 'renders pipe-continued hash attributes followed by " 本文"' do
      html = render(haml)
      expect(html).to eq("<p id=\"本\" title=\"日\">本文</p>\n<q>後</q>\n")
    end
  end

  context 'with the suffix "= 1" and LF line endings' do
    let(:haml) do
      ['%p{title: "日", |', '  id: "本"}= 1 |', '%q 後'].join("\n")
    end

    it 'renders pipe-continued hash attributes followed by "= 1"' do
      html = render(haml)
      expect(html).to eq("<p id=\"本\" title=\"日\">1</p>\n<q>後</q>\n")
    end
  end

  context 'with the suffix "" and LF line endings' do
    let(:haml) do
      ['%p{title: "日", |', '  id: "本"} |', '%q 後'].join("\n")
    end

    it 'renders pipe-continued hash attributes followed by ""' do
      html = render(haml)
      expect(html).to eq("<p id=\"本\" title=\"日\"></p>\n<q>後</q>\n")
    end
  end

  context 'with the suffix " 本文" and CRLF line endings' do
    let(:haml) do
      ['%p{title: "日", |', '  id: "本"} 本文 |', '%q 後'].join("\r\n")
    end

    it 'renders pipe-continued hash attributes followed by " 本文"' do
      html = render(haml)
      expect(html).to eq("<p id=\"本\" title=\"日\">本文</p>\n<q>後</q>\n")
    end
  end

  context 'with the suffix "= 1" and CRLF line endings' do
    let(:haml) do
      ['%p{title: "日", |', '  id: "本"}= 1 |', '%q 後'].join("\r\n")
    end

    it 'renders pipe-continued hash attributes followed by "= 1"' do
      html = render(haml)
      expect(html).to eq("<p id=\"本\" title=\"日\">1</p>\n<q>後</q>\n")
    end
  end

  context 'with the suffix "" and CRLF line endings' do
    let(:haml) do
      ['%p{title: "日", |', '  id: "本"} |', '%q 後'].join("\r\n")
    end

    it 'renders pipe-continued hash attributes followed by ""' do
      html = render(haml)
      expect(html).to eq("<p id=\"本\" title=\"日\"></p>\n<q>後</q>\n")
    end
  end

  context 'with a nested comment inside textarea and LF line endings' do
    let(:haml) do
      <<~HAML.chomp
        %textarea
          /
            B
          C
      HAML
    end

    let(:html) do
      <<~HTML
        <textarea><!--B-->
        C</textarea>
      HTML
    end

    it_behaves_like 'a compiled template'
  end

  context 'with captured content inside a compact tag and LF line endings' do
    let(:haml) do
      <<~HAML.chomp
        %p<
          != wrap.call do
            A
      HAML
    end

    let(:html) do
      <<~HTML
        <p>[A]</p>
      HTML
    end

    let(:locals) do
      { wrap: ->(&block) { "[#{block.call}]" } }
    end

    it_behaves_like 'a compiled template'
  end

  context 'with a failing attribute in a capture and LF line endings' do
    let(:haml) do
      <<~HAML.chomp
        = wrap.call do
          before
          %i{x: fail_value.call}
        - rescue
          recovered
      HAML
    end

    let(:html) do
      <<~HTML
        recovered
      HTML
    end

    let(:locals) do
      { fail_value: -> { raise }, wrap: ->(&block) { block.call } }
    end

    it_behaves_like 'a compiled template'
  end

  context 'with consecutive dynamic tags in repeated yields and LF line endings' do
    let(:haml) do
      <<~HAML.chomp
        = twice.call do
          %b{x: value}
          %i{x: value,
            y: fail_value.call}
        - rescue
          recovered
      HAML
    end

    let(:html) do
      <<~HTML
        recovered
        |recovered
      HTML
    end

    it 'groups consecutive tags with dynamic attributes in each yield' do
      twice = ->(&block) { [block.call, block.call].join('|') }

      expect(render(haml, fail_value: -> { raise }, twice:, value: 1)).to eq(html)
    end
  end

  context 'with a nested begin and LF line endings' do
    let(:haml) do
      <<~HAML.chomp
        = wrap.call do
          - begin
            before
            %i{x: fail_value.call}
          - rescue
            recovered
      HAML
    end

    let(:html) do
      <<~HTML
        before
        &lt;i x=&quot;recovered
      HTML
    end

    let(:locals) do
      { fail_value: -> { raise }, wrap: ->(&block) { block.call } }
    end

    it_behaves_like 'a compiled template'
  end

  context 'with a silent raise in a capture and LF line endings' do
    let(:haml) do
      <<~HAML.chomp
        = wrap.call do
          before
          - raise
        - rescue
          recovered
        - ensure
          done
      HAML
    end

    let(:html) do
      <<~HTML
        before
        recovered
        done
      HTML
    end

    let(:locals) do
      { wrap: ->(&block) { block.call } }
    end

    it_behaves_like 'a compiled template'
  end

  context 'with a final newline in the template' do
    it 'keeps the newline after an ordinary tag' do
      expect(render("%p Hello\n")).to eq("<p>Hello</p>\n")
    end

    it 'trims the newline after a tag with both whitespace markers' do
      expect(render("%p<>\n  = greeting\n", greeting: 'Hello')).to eq('<p>Hello</p>')
    end

    it 'omits the newline after a yielding helper returns a number' do
      expect(render("= 2.times do\n  inside\n")).to eq('2')
    end

    it 'omits the newline after a trimmed tag at the start of a branch' do
      expect(render("a\n- if true\n  %b> c\n")).to eq('a<b>c</b>')
    end
  end

  context 'with a trimmed sibling after a loop' do
    let(:haml) do
      <<~HAML
        - xs.each do |i|
          %i= i
        %b> B
      HAML
    end

    let(:html) do
      <<~HTML.chomp
        <i>1</i>
        <i>2</i>
        <b>B</b>
      HTML
    end

    let(:locals) do
      { xs: [1, 2] }
    end

    it_behaves_like 'a template with LF and CRLF line endings'
  end

  context 'with a trimmed sibling after unless' do
    let(:haml) do
      <<~HAML
        - unless false
          A
        %b> B
      HAML
    end

    let(:html) do
      <<~HTML.chomp
        A
        <b>B</b>
      HTML
    end

    it_behaves_like 'a template with LF and CRLF line endings'
  end

  context 'with nested conditions before a trimmed tag' do
    let(:haml) do
      <<~HAML
        - if true
          - if true
            A
        %b> B
      HAML
    end

    let(:html) do
      <<~HTML.chomp
        A<b>B</b>
      HTML
    end

    it_behaves_like 'a template with LF and CRLF line endings'
  end

  context 'with a trimmed tag in else and CRLF line endings' do
    let(:haml) do
      <<~HAML.chomp.gsub("\n", "\r\n")
        - if true
          A
        - else
          %b> B
      HAML
    end

    let(:html) do
      <<~HTML
        A
      HTML
    end

    it_behaves_like 'a compiled template'
  end

  context 'with a conditional inside pre and CRLF line endings' do
    let(:haml) do
      <<~HAML.chomp.gsub("\n", "\r\n")
        %pre
          A
          - if true
            B
          C
      HAML
    end

    let(:html) do
      <<~HTML
        <pre>A
        BC</pre>
      HTML
    end

    it_behaves_like 'a compiled template'
  end

  context 'with an empty else inside textarea and CRLF line endings' do
    let(:haml) do
      <<~HAML.chomp.gsub("\n", "\r\n")
        %textarea
          - if true
            B
          - else
            -# empty
          C
      HAML
    end

    let(:html) do
      <<~HTML
        <textarea>B
        C</textarea>
      HTML
    end

    it_behaves_like 'a compiled template'
  end

  context 'with a conditional inside another branch and CRLF line endings' do
    let(:haml) do
      <<~HAML.chomp.gsub("\n", "\r\n")
        %pre
          - if true
            - if true
              B
            - else
              D
          - else
            E
          C
      HAML
    end

    let(:html) do
      <<~HTML
        <pre>B
        C</pre>
      HTML
    end

    it_behaves_like 'a compiled template'
  end

  context 'with a final branch inside a compact tag and CRLF line endings' do
    let(:haml) do
      <<~HAML.chomp.gsub("\n", "\r\n")
        %span<
          - if false
            A
          - else
            B
          C
      HAML
    end

    let(:html) do
      <<~HTML
        <span>BC</span>
      HTML
    end

    it_behaves_like 'a compiled template'
  end

  context 'with a loop inside pre and CRLF line endings' do
    let(:haml) do
      <<~HAML.chomp.gsub("\n", "\r\n")
        %pre
          - 2.times do
            %i B
          C
      HAML
    end

    let(:html) do
      <<~HTML
        <pre><i>B</i><i>B</i>C</pre>
      HTML
    end

    it_behaves_like 'a compiled template'
  end

  context 'with a skipped loop inside pre and CRLF line endings' do
    let(:haml) do
      <<~HAML.chomp.gsub("\n", "\r\n")
        %pre
          A
          - 0.times do
            B
          C
      HAML
    end

    let(:html) do
      <<~HTML
        <pre>A
        C</pre>
      HTML
    end

    it_behaves_like 'a compiled template'
  end

  context 'with a nested comment inside textarea and CRLF line endings' do
    let(:haml) do
      <<~HAML.chomp.gsub("\n", "\r\n")
        %textarea
          /
            B
          C
      HAML
    end

    let(:html) do
      <<~HTML
        <textarea><!--B-->
        C</textarea>
      HTML
    end

    it_behaves_like 'a compiled template'
  end

  context 'with a space before a continuation marker' do
    let(:haml) do
      <<~HAML
        one |
          two |
        %b> B
      HAML
    end

    let(:html) do
      <<~HTML.chomp
        one two <b>B</b>
      HTML
    end

    it_behaves_like 'a template with LF and CRLF line endings'
  end

  context 'with an interpolated plain filter' do
    let(:haml) do
      <<~'HAML'
        :plain
          t #{x}
        %b> B
      HAML
    end

    let(:html) do
      <<~HTML.chomp
        t X
        <b>B</b>
      HTML
    end

    let(:locals) do
      { x: 'X' }
    end

    it_behaves_like 'a template with LF and CRLF line endings'
  end

  context 'with captured content inside a compact tag and CRLF line endings' do
    let(:haml) do
      <<~HAML.chomp.gsub("\n", "\r\n")
        %p<
          != wrap.call do
            A
      HAML
    end

    let(:html) do
      <<~HTML
        <p>[A]</p>
      HTML
    end

    let(:locals) do
      { wrap: ->(&block) { "[#{block.call}]" } }
    end

    it_behaves_like 'a compiled template'
  end

  context 'with a failing attribute in a capture and CRLF line endings' do
    let(:haml) do
      <<~HAML.chomp.gsub("\n", "\r\n")
        = wrap.call do
          before
          %i{x: fail_value.call}
        - rescue
          recovered
      HAML
    end

    let(:html) do
      <<~HTML
        recovered
      HTML
    end

    let(:locals) do
      { fail_value: -> { raise }, wrap: ->(&block) { block.call } }
    end

    it_behaves_like 'a compiled template'
  end

  context 'with consecutive dynamic tags in repeated yields and CRLF line endings' do
    let(:haml) do
      <<~HAML.chomp.gsub("\n", "\r\n")
        = twice.call do
          %b{x: value}
          %i{x: value,
            y: fail_value.call}
        - rescue
          recovered
      HAML
    end

    let(:html) do
      <<~HTML
        recovered
        |recovered
      HTML
    end

    it 'groups consecutive tags with dynamic attributes in each yield' do
      twice = ->(&block) { [block.call, block.call].join('|') }

      expect(render(haml, fail_value: -> { raise }, twice:, value: 1)).to eq(html)
    end
  end

  context 'with a nested begin and CRLF line endings' do
    let(:haml) do
      <<~HAML.chomp.gsub("\n", "\r\n")
        = wrap.call do
          - begin
            before
            %i{x: fail_value.call}
          - rescue
            recovered
      HAML
    end

    let(:html) do
      <<~HTML
        before
        &lt;i x=&quot;recovered
      HTML
    end

    let(:locals) do
      { fail_value: -> { raise }, wrap: ->(&block) { block.call } }
    end

    it_behaves_like 'a compiled template'
  end

  context 'with a silent raise in a capture and CRLF line endings' do
    let(:haml) do
      <<~HAML.chomp.gsub("\n", "\r\n")
        = wrap.call do
          before
          - raise
        - rescue
          recovered
        - ensure
          done
      HAML
    end

    let(:html) do
      <<~HTML
        before
        recovered
        done
      HTML
    end

    let(:locals) do
      { wrap: ->(&block) { block.call } }
    end

    it_behaves_like 'a compiled template'
  end

  context 'with a Haml comment before a trimmed tag' do
    let(:haml) do
      <<~HAML
        A
        -# hidden
        %b> B
      HAML
    end

    let(:html) do
      <<~HTML.chomp
        A
        <b>B</b>
      HTML
    end

    it_behaves_like 'a template with LF and CRLF line endings'
  end

  context 'with trailing space before a pipe' do
    let(:haml) do
      <<~HAML.chomp
        a |
          b |
        c
      HAML
    end

    let(:html) do
      "a b \nc\n"
    end

    it_behaves_like 'a compiled template'
  end

  context 'with blank lines before a continued interpolation' do
    let(:haml) do
      "a |  \r\n\r\n  \#{value} |"
    end

    let(:html) do
      "a &lt; \n"
    end

    let(:locals) do
      { value: '<' }
    end

    it_behaves_like 'a compiled template'
  end

  context 'with continued interpolation arguments' do
    let(:haml) do
      <<~'HAML'.chomp
        x = #{ "a". |
          slice(0, |
          1) } |
      HAML
    end

    let(:html) do
      "x = a \n"
    end

    it_behaves_like 'a compiled template'
  end

  context 'with a continued method call' do
    let(:haml) do
      <<~'HAML'.chomp
        x = #{ "a". |
          upcase } |
      HAML
    end

    let(:html) do
      "x = A \n"
    end

    it_behaves_like 'a compiled template'
  end

  context 'with an unclosed hash' do
    let(:haml) do
      <<~HAML.chomp
        %div
          %p{title: 'x'
      HAML
    end

    it 'reports the opening brace of unclosed hash attributes' do
      expect { render(haml) }.to raise_error(ArgumentError, /Line 2: unclosed attribute hash/)
    end
  end

  context 'with a byte order mark in binary and UTF-8 sources' do
    it 'strips a UTF-8 BOM without changing the original binary string' do
      expect(Object.new.instance_eval(described_class.compile("\uFEFF%p 日本".b.freeze))).to eq("<p>日本</p>\n")
      expect(Object.new.instance_eval(described_class.compile("\uFEFF%br"))).to eq("<br>\n")
    end
  end

  context 'with attribute values in a binary source' do
    it 'renders non-ASCII attribute values from a binary source' do
      expect(render_encoded_source("%p{title: '🍣', 'lang' => 'ja'}".b)).to eq(%(<p lang="ja" title="🍣"></p>\n))
    end
  end

  context 'with declared Windows-31J input' do
    let(:haml) do
      "-# coding: Windows-31J\n".b + "%p(title='日本') 日本語 \#{'語'}".encode('Windows-31J').b
    end

    let(:html) do
      <<~HTML
        <p title="日本">日本語 語</p>
      HTML
    end

    it 'renders static text, attributes and Ruby literals in a declared encoding' do
      expect(render_encoded_source(haml.freeze)).to eq(html)
    end
  end

  context 'with non-UTF-8 input without a declaration' do
    it 'renders a source tagged with a non-UTF-8 encoding without a declaration' do
      expect(render_encoded_source('%p 日本語'.encode('Windows-31J'))).to eq("<p>日本語</p>\n")
      expect(render_encoded_source('%p 日本語'.encode('UTF-16LE'))).to eq("<p>日本語</p>\n")
    end
  end

  context 'with EUC-JP and Emacs-style encoding declarations' do
    it 'renders other declared encodings and the Emacs-style declaration' do
      euc = "-# coding: EUC-JP\n".b + '%p 日本'.encode('EUC-JP').b
      emacs = "-# -*- coding: Windows-31J -*-\n".b + '%p 日本'.encode('Windows-31J').b
      expect(render_encoded_source(euc)).to eq("<p>日本</p>\n")
      expect(render_encoded_source(emacs)).to eq("<p>日本</p>\n")
    end
  end

  context 'with a declaration following a byte order mark' do
    let(:haml) do
      "\xEF\xBB\xBF-# coding: Windows-31J\n".b + '%p 日本'.encode('Windows-31J').b
    end

    let(:html) do
      <<~HTML
        <p>日本</p>
      HTML
    end

    it 'renders a declared encoding after a UTF-8 BOM' do
      expect(render_encoded_source(haml)).to eq(html)
    end
  end

  context 'with a declaration on the second line' do
    let(:haml) do
      "-# hello\n-# coding: Windows-31J\n".b + '%p 日本'.encode('Windows-31J').b
    end

    it 'does not apply an encoding declaration after the first line' do
      expect { described_class.compile(haml) }.to raise_error(Hamli::TemplateError, /Line 3: invalid UTF-8/)
    end
  end

  context 'with an unknown encoding' do
    let(:haml) do
      <<~HAML.chomp
        -# coding: NoSuchEncoding
        %p hi
      HAML
    end

    it 'reports an unknown declared encoding' do
      expect { described_class.compile(haml) }
        .to raise_error(Hamli::TemplateError, /Line 1: unknown encoding NoSuchEncoding/)
    end
  end

  context 'with unsupported encoding declarations' do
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
  end

  context 'with invalid declared input' do
    let(:haml) do
      "-# coding: Windows-31J\r\n%p ok\r\n%p a\x82 b".b
    end

    it 'reports the line containing an invalid byte in a declared encoding' do
      expect { described_class.compile(haml) }
        .to raise_error(Hamli::TemplateError, /Line 3: invalid Windows-31J character/) do |error|
          expect(error.location.slice.b).to eq("\x82".b)
        end
    end
  end

  context 'with an undefined character conversion' do
    let(:haml) do
      "-# coding: Windows-31J\n%p a\x82@b".b
    end

    it 'reports a character that cannot be converted to UTF-8' do
      expect { described_class.compile(haml) }
        .to raise_error(Hamli::TemplateError, /Line 2: Windows-31J character cannot be converted to UTF-8/)
    end
  end

  context 'with UTF-16 and UTF-32 sources' do
    it 'converts templates in encodings that are not ASCII compatible' do
      expect(described_class.compile(<<~HAML.encode('UTF-16BE'))).to eq(described_class.compile("%p あ\n"))
        %p あ
      HAML
      expect(described_class.compile(<<~HAML.encode('UTF-16LE'))).to eq(described_class.compile("%p あ\n"))
        %p あ
      HAML
      expect(described_class.compile(<<~HAML.encode('UTF-32BE'))).to eq(described_class.compile("%p あ\n"))
        %p あ
      HAML
      expect(described_class.compile(<<~HAML.encode('UTF-32LE'))).to eq(described_class.compile("%p あ\n"))
        %p あ
      HAML
    end
  end

  context 'with an invalid UTF-16 character' do
    let(:haml) do
      ("%p ok\n%p x".encode('UTF-16LE').b + "\x00\xD8".b).force_encoding('UTF-16LE')
    end

    it 'reports the line containing an invalid UTF-16 character' do
      expect { described_class.compile(haml) }
        .to raise_error(Hamli::TemplateError, /Line 2: invalid UTF-16LE character/)
    end
  end

  context 'with invalid UTF-8 after CRLF' do
    let(:haml) do
      "foo\r\nbar\r\nb\xFEaz".b
    end

    it 'reports the line containing an invalid UTF-8 byte' do
      expect { described_class.compile(haml) }.to raise_error(ArgumentError, /Line 3: invalid UTF-8/)
    end
  end

  context 'with initial indentation' do
    let(:haml) do
      '  %a'
    end

    it 'rejects invalid indentation' do
      expect { described_class.compile(haml) }.to raise_error(ArgumentError, /Line 1/)
    end
  end

  context 'with invalid nesting' do
    let(:haml) do
      <<~HAML.chomp
        %p= 1
          %b hi
      HAML
    end

    it 'raises a template error for invalid nesting' do
      expect { described_class.compile(haml) }.to raise_error(Hamli::TemplateError, /Line 1: cannot nest/)
    end
  end

  context 'with an unknown filter' do
    let(:haml) do
      <<~HAML.chomp
        %div
          :custom
            hi
      HAML
    end

    it 'distinguishes an unknown filter from a syntax error' do
      expect(described_class.parse(haml)).to be_success
      expect { described_class.compile(haml) }.to raise_error(Hamli::UnsupportedFeatureError)
      expect(Hamli::UnsupportedFeatureError.superclass).to eq(StandardError)
    end
  end

  context 'with a filename and invalid indentation' do
    let(:haml) do
      <<~HAML.chomp
        %div
          %p
         %b
      HAML
    end

    it 'includes the filename and line in a syntax error' do
      expect { described_class.compile(haml, filename: 'app/views/pages/show.html.haml') }
        .to raise_error(Hamli::TemplateError, 'app/views/pages/show.html.haml:3: unexpected indentation') do |error|
          expect(error).to have_attributes(filename: 'app/views/pages/show.html.haml', line: 3, location: have_attributes(start_line: 3))
        end
    end
  end

  context 'with an omitted or empty filename' do
    let(:haml) do
      '  %a'
    end

    it 'keeps the previous syntax error message without a filename' do
      expect { described_class.compile(haml) }.to raise_error(Hamli::TemplateError, 'Line 1: unexpected indentation') do |error|
        expect(error).to have_attributes(filename: nil, line: 1)
      end
      expect { described_class.compile(haml, filename: '') }.to raise_error(Hamli::TemplateError, 'Line 1: unexpected indentation')
    end
  end

  context 'with a byte order mark before invalid syntax' do
    let(:haml) do
      "\uFEFF%div\n  =".b
    end

    it 'reports the first diagnostic at its normalized location' do
      expect { described_class.compile(haml) }.to raise_error(Hamli::TemplateError) do |error|
        expect(error.line).to eq(2)
        expect(error.location.start_character_column).to eq(2)
      end
    end
  end

  context 'with an invalid continued attribute' do
    let(:haml) do
      "%p(foo='bar'\r\n日本 'bad')"
    end

    it 'reports the offending attribute on the continuation line' do
      expect { described_class.compile(haml) }.to raise_error(Hamli::TemplateError) do |error|
        expect(error.line).to eq(2)
        expect(error.message).to include('invalid attribute list')
      end
    end
  end

  context 'with Windows-31J and CRLF' do
    let(:haml) do
      "-# coding: Windows-31J\r\n".b + "%p 猫\r\n%p 犬\r\n  %span 猫\r\n".encode('Windows-31J').b
    end

    it 'maps a syntax error in a declared Windows-31J template with CRLF back to the original bytes' do
      error = compilation_error(haml)

      expect(error.message).to eq('app/views/pages/show.html.haml:4: unexpected indentation')
      expect_original_location(error, haml, "%span \x94L\r\n".b, line: 4)
      expect(error.location.start_character_column).to eq(2)
    end
  end

  context 'with Windows-31J tagged as UTF-8' do
    let(:haml) do
      ("-# coding: Windows-31J\n".b + "%p 猫\n= \n".encode('Windows-31J').b).force_encoding('UTF-8')
    end

    it 'maps a syntax error in a declared Windows-31J template tagged as UTF-8 back to the original bytes' do
      error = compilation_error(haml)

      expect(error.message).to eq('app/views/pages/show.html.haml:3: expected Ruby expression')
      expect_original_location(error, haml, '='.b, line: 3)
    end
  end

  context 'with a byte order mark before Windows-31J' do
    let(:haml) do
      "\xEF\xBB\xBF-# coding: Windows-31J\n".b + "%p 猫\n= \n".encode('Windows-31J').b
    end

    it 'maps a syntax error after a UTF-8 BOM and a Windows-31J declaration back to the original bytes' do
      error = compilation_error(haml)

      expect_original_location(error, haml, '='.b, line: 3)
      expect(error.location.start_byte_offset).to eq(haml.b.byteindex('='))
    end
  end

  context 'with an ISO-2022-JP declaration' do
    let(:haml) do
      "-# coding: ISO-2022-JP\n".b + "%p 猫\n  犬\n".encode('ISO-2022-JP').b
    end

    it 'maps a syntax error in a declared ISO-2022-JP template back to the original bytes' do
      error = compilation_error(haml)

      expect(error.message).to eq('app/views/pages/show.html.haml:3: unexpected indentation')
      expect_original_location(error, haml, "\e$B8$\e(B\n".b, line: 3)
    end
  end

  context 'with UTF-16LE' do
    let(:haml) do
      "%p 猫\n= \n".encode('UTF-16LE')
    end

    it 'maps a syntax error in a UTF-16LE template without a BOM back to the original bytes' do
      error = compilation_error(haml)

      expect_original_location(error, haml, '='.encode('UTF-16LE'), line: 2)
      expect(error.location.start_byte_offset).to eq(haml.b.byteindex('='.encode('UTF-16LE').b))
    end
  end

  context 'with UTF-16LE and CRLF' do
    let(:haml) do
      "\uFEFF%p 猫\r\n= \r\n".encode('UTF-16LE')
    end

    it 'maps a syntax error in a UTF-16LE template with a BOM and CRLF back to the original bytes' do
      error = compilation_error(haml)

      expect_original_location(error, haml, '='.encode('UTF-16LE'), line: 2)
    end
  end

  context 'with UTF-16BE' do
    let(:haml) do
      "%p 猫\r\n= \r\n".encode('UTF-16BE')
    end

    it 'maps a syntax error in a UTF-16BE template back to the original bytes' do
      error = compilation_error(haml)

      expect_original_location(error, haml, '='.encode('UTF-16BE'), line: 2)
    end
  end

  context 'with an invalid UTF-8 character column' do
    let(:haml) do
      "%p 猫\n= \n".b
    end

    it 'keeps byte offsets and restores character offsets for an ASCII-8BIT UTF-8 template' do
      error = compilation_error(haml)

      expect_original_location(error, haml, '='.b, line: 2)
      expect(error.location.start_character_offset).to eq(7)
      expect(described_class.parse(haml).errors.first.location.start_character_offset).to eq(error.location.start_character_offset)
    end
  end

  context 'with a UTF-8 byte order mark' do
    let(:haml) do
      "%p 猫\n= \n"
    end

    it 'keeps the original location of a UTF-8 syntax error' do
      error = compilation_error(haml)

      expect_original_location(error, haml, '=', line: 2)
      expect(error.location.start_character_offset).to eq(5)
    end
  end

  context 'with valid Windows-31J' do
    let(:haml) do
      "-# coding: Windows-31J\n".b + '%p 猫'.encode('Windows-31J').b
    end

    let(:html) do
      <<~HTML
        <p>猫</p>
      HTML
    end

    it 'does not build an offset map while compiling a valid template' do
      allow(Hamli::OriginalOffsetMap).to receive(:new).and_call_original

      expect(Object.new.instance_eval(described_class.compile(haml))).to eq(html)
      expect(Hamli::OriginalOffsetMap).not_to have_received(:new)
    end
  end

  context 'with a converted template containing a syntax error' do
    let(:haml) do
      "-# coding: Windows-31J\n".b + "%p 猫\n= \n".encode('Windows-31J').b
    end

    it 'builds an offset map only after a syntax error in a converted template' do
      allow(Hamli::OriginalOffsetMap).to receive(:new).and_call_original

      expect { described_class.compile(haml) }.to raise_error(Hamli::TemplateError)
      expect(Hamli::OriginalOffsetMap).to have_received(:new).once
    end
  end

  context 'with an unknown encoding and a filename' do
    let(:haml) do
      <<~HAML.chomp
        -# coding: NoSuchEncoding
        %p hi
      HAML
    end

    it 'includes the filename and line in an encoding error' do
      expect { described_class.compile(haml, filename: 'app/views/pages/show.html.haml') }
        .to raise_error(Hamli::TemplateError, 'app/views/pages/show.html.haml:1: unknown encoding NoSuchEncoding')
    end
  end

  context 'with an invalid Windows-31J byte' do
    let(:haml) do
      "-# coding: Windows-31J\r\n%p ok\r\n%p a\x82 b".b
    end

    it 'reports an invalid byte in a declared Windows-31J template on the original input' do
      error = compilation_error(haml)

      expect(error.message).to eq('app/views/pages/show.html.haml:3: invalid Windows-31J character')
      expect_original_location(error, haml, "\x82".b, line: 3)
      expect(error.location.start_byte_column).to eq(4)
    end
  end

  context 'with an undefined Windows-31J conversion' do
    let(:haml) do
      "-# coding: Windows-31J\n".b + "%p 猫\n".encode('Windows-31J').b + "%p \x82@b\n".b
    end

    it 'reports an undefined Windows-31J conversion on the original input' do
      error = compilation_error(haml)

      expect(error.message).to eq('app/views/pages/show.html.haml:3: Windows-31J character cannot be converted to UTF-8')
      expect_original_location(error, haml, "\x82@".b, line: 3)
    end
  end

  context 'with a byte order mark and invalid Windows-31J' do
    let(:haml) do
      "\xEF\xBB\xBF-# coding: Windows-31J\r\n".b + "%p 猫\r\n".encode('Windows-31J').b + "%p a\x82 b\r\n".b
    end

    it 'keeps the UTF-8 BOM in the location of an invalid byte in a declared Windows-31J template' do
      error = compilation_error(haml)

      expect_original_location(error, haml, "\x82".b, line: 3)
      expect(error.location.start_byte_offset).to eq(haml.b.byteindex("\x82".b))
    end
  end

  context 'with a byte order mark and an unknown encoding' do
    let(:haml) do
      "\xEF\xBB\xBF-# coding: NoSuchEncoding\n%p hi\n".b
    end

    it 'keeps the UTF-8 BOM in the location of an unknown encoding declaration' do
      error = compilation_error(haml)

      expect(error.message).to eq('app/views/pages/show.html.haml:1: unknown encoding NoSuchEncoding')
      expect_original_location(error, haml, 'NoSuchEncoding', line: 1)
      expect(error.location.start_byte_offset).to eq(14)
    end
  end

  context 'with a byte order mark and an unsupported encoding' do
    let(:haml) do
      "\xEF\xBB\xBF-# -*- coding: UTF-7 -*-\r\n%p hi\r\n".b
    end

    it 'keeps the UTF-8 BOM in the location of an unsupported Emacs-style encoding declaration' do
      error = compilation_error(haml)

      expect(error.message).to eq('app/views/pages/show.html.haml:1: unsupported encoding UTF-7')
      expect_original_location(error, haml, 'UTF-7', line: 1)
    end
  end

  context 'with an unknown encoding without a byte order mark' do
    let(:haml) do
      "-# coding: NoSuchEncoding\r\n%p hi\r\n".b
    end

    it 'reports an unknown encoding declaration without a BOM on the original input' do
      error = compilation_error(haml)

      expect_original_location(error, haml, 'NoSuchEncoding', line: 1)
    end
  end

  context 'with an invalid ISO-2022-JP sequence' do
    let(:haml) do
      "-# coding: ISO-2022-JP\n".b + "%p 猫\n".encode('ISO-2022-JP').b + "%p \e$B!\n".b
    end

    it 'reports an invalid ISO-2022-JP sequence on the original input' do
      error = compilation_error(haml)

      expect(error.message).to eq('app/views/pages/show.html.haml:3: invalid ISO-2022-JP character')
      expect_original_location(error, haml, "\e".b, line: 3)
    end
  end

  context 'with an invalid UTF-16LE surrogate' do
    let(:haml) do
      ("%p ok\n%p x".encode('UTF-16LE').b + "\x00\xD8".b).force_encoding('UTF-16LE')
    end

    it 'reports an invalid UTF-16LE surrogate on the original input' do
      error = compilation_error(haml)

      expect(error.message).to eq('app/views/pages/show.html.haml:2: invalid UTF-16LE character')
      expect_original_location(error, haml, "\x00\xD8".b, line: 2)
    end
  end

  context 'with a UTF-16LE surrogate before CRLF' do
    let(:haml) do
      ("\uFEFF%p 猫\r\n%p ok\r\n%p x".encode('UTF-16LE').b + "\x00\xD8".b + "\r\x00\n\x00".b).force_encoding('UTF-16LE')
    end

    it 'reports an invalid UTF-16LE surrogate after a BOM and CRLF lines on the original input' do
      error = compilation_error(haml)

      expect_original_location(error, haml, "\x00\xD8".b, line: 3)
      expect(error.location.start_byte_offset).to eq(haml.b.byteindex("\x00\xD8".b))
    end
  end

  context 'with a truncated UTF-16LE character' do
    let(:haml) do
      ("%p ok\r\n%p x\r\n".encode('UTF-16LE').b + "\x41".b).force_encoding('UTF-16LE')
    end

    it 'reports an incomplete UTF-16LE byte at the end on the original input' do
      error = compilation_error(haml)

      expect_original_location(error, haml, 'A', line: 3)
    end
  end

  context 'with a UTF-16BE surrogate' do
    let(:haml) do
      ("\uFEFF%p 猫\n%p x".encode('UTF-16BE').b + "\xD8\x00".b).force_encoding('UTF-16BE')
    end

    it 'reports an invalid UTF-16BE surrogate after a BOM on the original input' do
      error = compilation_error(haml)

      expect_original_location(error, haml, "\xD8\x00".b, line: 2)
    end
  end

  context 'with little-endian UTF-16' do
    let(:haml) do
      ("\uFEFF%p 猫\n%p ok\n%p x".encode('UTF-16LE').b + "\x00\xD8".b).force_encoding('UTF-16')
    end

    it 'reports an invalid surrogate in a UTF-16 template with a little endian BOM on the original input' do
      error = compilation_error(haml)

      expect(error.message).to eq('app/views/pages/show.html.haml:3: invalid UTF-16 character')
      expect_original_location(error, haml, "\x00\xD8".b, line: 3)
    end
  end

  context 'with big-endian UTF-16' do
    let(:haml) do
      ("\uFEFF%p 猫\n%p x".encode('UTF-16BE').b + "\xD8\x00".b).force_encoding('UTF-16')
    end

    it 'reports an invalid surrogate in a UTF-16 template with a big endian BOM on the original input' do
      error = compilation_error(haml)

      expect_original_location(error, haml, "\xD8\x00".b, line: 2)
    end
  end

  context 'with UTF-16 without a byte order mark' do
    let(:haml) do
      "%p a\n".encode('UTF-16BE').force_encoding('UTF-16')
    end

    it 'reports a UTF-16 template without a BOM at the start of the original input' do
      error = compilation_error(haml)

      expect(error.message).to eq('app/views/pages/show.html.haml:1: invalid UTF-16 character')
      expect_original_location(error, haml, "\x00%".b, line: 1)
    end
  end

  context 'with an invalid UTF-32LE character' do
    let(:haml) do
      ("\uFEFF%p 猫\r\n%p x".encode('UTF-32LE').b + "\x00\x00\x11\x00".b).force_encoding('UTF-32LE')
    end

    it 'reports an invalid UTF-32LE character after a BOM on the original input' do
      error = compilation_error(haml)

      expect_original_location(error, haml, "\x00\x00\x11\x00".b, line: 2)
    end
  end

  context 'with little-endian UTF-32' do
    let(:haml) do
      ("\uFEFF%p 猫\n%p x".encode('UTF-32LE').b + "\x00\x00\x11\x00".b).force_encoding('UTF-32')
    end

    it 'reports an invalid character in a UTF-32 template with a little endian BOM on the original input' do
      error = compilation_error(haml)

      expect_original_location(error, haml, "\x00\x00\x11\x00".b, line: 2)
    end
  end

  context 'with a failed encoding conversion' do
    let(:haml) do
      ("%p ok\n%p x".encode('UTF-16LE').b + "\x00\xD8".b).force_encoding('UTF-16LE')
    end

    it 'does not build an offset map when encoding conversion fails' do
      allow(Hamli::OriginalOffsetMap).to receive(:new).and_call_original

      expect { described_class.compile(haml) }.to raise_error(Hamli::TemplateError)
      expect(Hamli::OriginalOffsetMap).not_to have_received(:new)
    end
  end

  context 'with a valid UTF-16 template' do
    let(:haml) do
      "\uFEFF%p 猫\n".encode('UTF-16BE')
    end

    it 'does not build an offset map while compiling a valid UTF-16 template' do
      allow(Hamli::OriginalOffsetMap).to receive(:new).and_call_original

      expect(described_class.compile(haml)).to eq(described_class.compile("%p 猫\n"))
      expect(Hamli::OriginalOffsetMap).not_to have_received(:new)
    end
  end

  context 'with an unknown nested filter' do
    let(:haml) do
      <<~HAML.chomp
        %div
          :custom
            hi
      HAML
    end

    it 'locates the unknown filter' do
      expect { described_class.compile(haml) }.to raise_error(Hamli::UnsupportedFeatureError, 'Line 2: unsupported filter custom') do |error|
        expect(error.line).to eq(2)
        expect(error.location.start_character_column).to eq(2)
      end
    end
  end

  context 'with a filename and an unsupported filter' do
    let(:haml) do
      <<~HAML.chomp
        %div
          :custom
            hi
      HAML
    end

    it 'includes the filename in an unsupported filter error' do
      expect { described_class.compile(haml, filename: 'app/views/pages/show.html.haml') }
        .to raise_error(Hamli::UnsupportedFeatureError, 'app/views/pages/show.html.haml:2: unsupported filter custom') do |error|
          expect(error).to have_attributes(filename: 'app/views/pages/show.html.haml', line: 2, location: have_attributes(start_character_column: 2))
        end
    end
  end

  context 'with a misspelled option' do
    let(:haml) do
      <<~HAML.chomp
        %p= "<x>"
      HAML
    end

    let(:html) do
      <<~HTML
        <p>&lt;x&gt;</p>
      HTML
    end

    it 'warns about a misspelled option name without changing the compiled result' do
      compiled = nil
      expect do
        compiled = described_class.compile(haml, escape_hmtl: false)
      end.to output("Hamli: ignoring unknown or unsupported options: :escape_hmtl\n").to_stderr
      expect(Object.new.instance_eval(compiled)).to eq(html)
    end
  end

  context 'with unsupported Haml options' do
    let(:haml) do
      <<~HAML.chomp
        %p hi
      HAML
    end

    it 'warns about unsupported Haml option names without showing their values' do
      expect do
        described_class.compile(haml, generator: 'secret-generator', preamble: 'secret-preamble', streaming: true)
      end.to output("Hamli: ignoring unknown or unsupported options: :generator, :preamble, :streaming\n").to_stderr
    end
  end

  context 'with a string key' do
    let(:haml) do
      <<~HAML.chomp
        %p hi
      HAML
    end

    it 'warns about an option name given as a string' do
      expect do
        described_class.compile(haml, **{ 'escape_html' => false })
      end.to output(%(Hamli: ignoring unknown or unsupported options: "escape_html"\n)).to_stderr
    end
  end

  context 'with supported options' do
    let(:haml) do
      <<~HAML.chomp
        %p hi
      HAML
    end

    it 'does not warn about supported option names' do
      expect do
        described_class.compile(haml, **supported_options)
      end.not_to output.to_stderr
    end
  end

  context 'with :javascript and :css formats' do
    let(:js_haml) do
      ":javascript\n  showMenu();\n"
    end

    let(:css_haml) do
      ":css\n  .notice { color: green; }\n"
    end

    it 'wraps :javascript with type and CDATA in xhtml format' do
      expect(Hamli::Template.new(format: :xhtml) { js_haml }.render)
        .to eq("<script type='text/javascript'>\n  //<![CDATA[\n    showMenu();\n  //]]>\n</script>\n")
    end

    it 'omits type and CDATA for :javascript in html4 and html5 formats' do
      expect(Hamli::Template.new(format: :html4) { js_haml }.render).to eq("<script>\n  showMenu();\n</script>\n")
      expect(Hamli::Template.new(format: :html5) { js_haml }.render).to eq("<script>\n  showMenu();\n</script>\n")
    end

    it 'wraps :css with type and CDATA in xhtml format' do
      expect(Hamli::Template.new(format: :xhtml) { css_haml }.render)
        .to eq("<style type='text/css'>\n  /*<![CDATA[*/\n    .notice { color: green; }\n  /*]]>*/\n</style>\n")
    end

    it 'omits type and CDATA for :css in html4 and html5 formats' do
      expect(Hamli::Template.new(format: :html4) { css_haml }.render).to eq("<style>\n  .notice { color: green; }\n</style>\n")
      expect(Hamli::Template.new(format: :html5) { css_haml }.render).to eq("<style>\n  .notice { color: green; }\n</style>\n")
    end
  end

  context 'with deprecated cdata and ugly options' do
    let(:js_haml) do
      ":javascript\n  foo()\n"
    end

    let(:css_haml) do
      ":css\n  a { color: red; }\n"
    end

    it 'warns and keeps XHTML CDATA output when cdata: false is given' do
      expect do
        expect(Hamli::Template.new(format: :xhtml, cdata: false) { js_haml }.render).to include("//<![CDATA[\n")
        expect(Hamli::Template.new(format: :xhtml, cdata: false) { css_haml }.render).to include("/*<![CDATA[*/\n")
      end.to output(/Hamli: ignoring unknown or unsupported options: :cdata/).to_stderr
    end

    it 'warns and keeps HTML5 plain output when cdata: false is given' do
      expect do
        expect(Hamli::Template.new(format: :html5, cdata: false) { js_haml }.render).to eq("<script>\n  foo()\n</script>\n")
        expect(Hamli::Template.new(format: :html5, cdata: false) { css_haml }.render).to eq("<style>\n  a { color: red; }\n</style>\n")
      end.to output(/Hamli: ignoring unknown or unsupported options: :cdata/).to_stderr
    end

    it 'warns about the deprecated ugly option without changing output' do
      expect do
        expect(Hamli::Template.new(ugly: true) { "%p hi\n" }.render).to eq("<p>hi</p>\n")
      end.to output("Hamli: ignoring unknown or unsupported options: :ugly\n").to_stderr
    end
  end

  def compilation_error(source, filename: 'app/views/pages/show.html.haml')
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
    expect(error.filename).to eq('app/views/pages/show.html.haml')
  end
end
