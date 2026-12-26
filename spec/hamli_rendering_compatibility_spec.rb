# frozen_string_literal: true

require 'action_view'
require 'haml'
require 'haml/template'
require 'hamli/attribute_renderer'
require_relative 'support/preservation_samples'
require_relative 'support/syntax_samples'
require_relative 'support/template_rendering'

RSpec.describe Hamli do
  include TemplateRendering

  describe 'adjacent text' do
    SyntaxSamples::ADJACENT_TEXT.each do |prefix, bodies|
      bodies.each do |body|
        context "with #{prefix}#{body}" do
          let(:source) do
            prefix + body
          end

          it 'renders the adjacent text like Haml' do
            expect(Hamli::Template.new { source }.render).to eq(Haml::Template.new { source.dup }.render)
          end
        end
      end
    end
  end

  describe 'attributes' do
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
  end

  describe 'continued attributes' do
    let(:view) do
      record_class = stub_const('Record', Struct.new(:id) { def to_key = [id] })
      Struct.new(:record).new(record_class.new(1))
    end

    let(:contents) do
      [
        '', ' |', '/', '/ |', "/ |\n  x |",
        ' 本文', ' x |', " x |\n  y |", " |\n  x |", " |\n  = 1 |", " |\n  \#{1} |", " |\n  %b x",
        '= 1', '= 1 |', "= 1 + |\n  2 |", "= [1, |\n  2,\n  3]", '!= "<" |', "! |\n  x |",
        ' | |', '|', "\t|", "\t本文"
      ]
    end

    def expect_same_rendering(source)
      aggregate_failures(source.inspect) do
        expect(render(Hamli::Template, source)).to eq(render(Haml::Template, source))
      end
    end

    def render(template_class, source)
      template_class.new { source }.render(view)
    rescue ScriptError, Haml::Error, Hamli::TemplateError
      :error
    end

    [
      "%p{a: 1, |\n  b: 2}",
      "%p{a: 1, |\n\n  b: 2 |\n  }",
      "%p{a: 1,\n  b: 2, |\n  c: 3}",
      "%p{a: 'x |\n  y'}",
      "%p{a: 'x |\n\n  y'}",
      "%p{a: '日 |', |\n  b: '|'}",
      "%p{a: 1, |\n  b: 2}(c='3' |\n  d='4')",
      "%p( |\n  a='1' |\n  b='2')",
      "%p(a='x |\n  y' |\n  )",
      "%p(a='x |\n  y')",
      "%p(a=\"日\#{1 + |\n  2}\" |\n  )",
      "%p(a='x |\n  \#{1 + |\n  2}' |\n  )",
      "%p[record, |\n  :x |\n  ]",
      '%p{a: 1}',
      '%p'
    ].product(["\n", "\r\n"]).each do |attributes, newline|
      it "matches Haml for #{attributes.inspect} with #{newline.inspect} line endings" do
        contents.each do |content|
          source = "#{attributes}#{content}\n%q= __LINE__".gsub("\n", newline)
          expect_same_rendering(source)
        end
      end
    end
  end

  describe 'filters' do
    [
      ":plain\n  x\n\ny",
      ":plain\n  \#{1}\ny",
      ":plain\n  \#{1}\n\ny",
      ":plain\n  \#{1}\n\n\ny",
      ":plain\n  \#{1}\n\n",
      ":plain\r\n  \#{1}\r\n\r\ny",
      "%pre\n  :plain\n    \#{1}\n\n%p y",
      "%textarea\n  :plain\n    \#{1}\n\n%p y",
      "%p\n  :plain\n        \t \t bar\n     baz\n",
      "%p\n  :plain\n        bar\n     baz\n",
      "%p\n  :escaped\n        bar\n     baz\n",
      "%p\n\t:plain\n\t\t\t\tbar\n\t\t\tbaz\n",
      "%p\n  :plain\n        bar\n",
      "%p\n  :escaped\n    bar\n      baz\n",
      "%p\n  :plain\n\n        bar\n     baz\n",
      "%p\n  :escaped\n  \n    bar\n",
      "%p\n  :plain\n      \n        bar\n     baz\n",
      "%p\n  :plain\n        bar\n\n     baz\n",
      '%p\n  :plain\n        #{1}bar\n     #{2}baz\n',
      "%p\n  :escaped\n        bar\n     \#{'  x'}\n",
      '%p\n  :plain\n        \#{bar}\n     baz\n',
      "%pre\n  :plain\n        bar\n     baz\n",
      "%textarea\n  :escaped\n        bar\n     baz\n",
      "%p\r\n  :plain\r\n\r\n        bar\r\n     baz\r\n",
      "%div\n  %p\n    :escaped\n          bar\n       baz\n",
      ':erb',
      "- foo = 'bar'\n:erb\n  <%= foo %>",
      ":erb\n  <% if true %>\n  ok\n  <% else %>\n  ng\n  <% end %>",
      ":erb\n  <%= 'foo' +\n      'bar' %>",
      "%div\r\n  :erb\r\n    <% if true %>\r\n      ok\r\n    <% end %>\r\n\r\n  %p After",
      ":markdown\n  # Haml",
      ":markdown\n  First paragraph\n\n  Another **paragraph**",
      ':markdown',
      ":markdown\n  # Haml\n  Yet another haml implementation",
      <<~'HAML',
        - project = '<Haml>'
        :markdown
          # #{project}
          #{'<&>'}
          Yet another haml implementation
      HAML
      ":markdown\n  \\\#{1} \#{1}",
      ":markdown\n  \#{1 +\n    2}",
      ":markdown\n  First\n\n  \#{__LINE__}",
      "%section\n  :markdown\n    # Title\n\n    Text\n  %hr"
    ].each do |source|
      it "matches Haml for #{source.inspect}" do
        expect(Hamli::Template.new { source }.render).to eq(Haml::Template.new { source }.render)
      end
    end

    %w[cdata css erb escaped javascript markdown plain preserve].each do |name|
      {
        'a blank first line' => "%pre\n  :NAME\n\n    a\n",
        'a deeply indented body' => "%pre\n  :NAME\n        a\n        b\n",
        'a deeply indented first line' => "%pre\n  :NAME\n        a\#{1}\n     b\n",
        'an empty body' => "%pre\n  :NAME\n%b z\n",
        'an empty body followed by blank lines' => ":NAME\n\n\n%b z\n",
        'CRLF newlines' => "%pre\r\n  :NAME\r\n\r\n      a  \r\n    b  \r\n%b z\r\n",
        'trailing whitespace after an interpolation' => "%pre\n  :NAME\n    a \#{1}  \n%b z\n",
        'trailing whitespace at the end of the template' => "%pre\n  :NAME\n    a  \n    b \t",
        'trailing whitespace before another element' => "%pre\n  :NAME\n    a  \n    b  \n\n%b z\n"
      }.each do |description, template|
        it "matches Haml for the #{name} filter with #{description}" do
          source = template.sub('NAME', name)
          expect(Hamli::Template.new { source }.render).to eq(Haml::Template.new { source }.render)
        end
      end
    end

    it 'preserves the outer buffer across consecutive ERB filters' do
      source = <<~HAML.chomp
        %p Before
        :erb
          <%= 1 %>
        :erb
          <%= 2 %>
        %p After
      HAML
      template = Hamli::Template.new(outvar: '_erbout') { source }
      expect(template.render).to eq(Haml::Template.new { source }.render)
    end

    %w[coffee coffeescript].each do |name|
      context "with :#{name}" do
        [
          ":#{name}\n  foo = ->\n    alert('hello')",
          ":#{name}\n  foo = ->\n    alert(\"\#{'<&>'}\")",
          ":#{name}\n  alert \"\\\#{name}\"",
          ":#{name}\n  jQuery ($) ->\n    console.log('\#{__LINE__}')\n    console.log('\#{__LINE__}')\n= __LINE__"
        ].each do |source|
          it "matches Haml for #{source.inspect}" do
            expect(Hamli::Template.new { source }.render).to eq(Haml::Template.new { source }.render)
          end
        end
      end
    end
  end

  describe 'preserved whitespace' do
    PreservationSamples::CASES.each do |content, preserved|
      it "preserves #{content.inspect} like Haml" do
        expect(described_class.const_get(:Helpers).preserve(content)).to eq(preserved)
        expect(described_class.const_get(:Helpers).preserve(content)).to eq(Haml::Helpers.preserve(content))
      end
    end

    it 'matches Haml find_and_preserve for pre, textarea and code' do
      html = "<pre>a\r\nb</pre><textarea>c\rd</textarea><code>e\nf\n</code>"

      expect(Hamli::Preserver.find_and_preserve(html, Hamli::Preserver::DEFAULT_TAGS))
        .to eq(Haml::Compiler::ScriptCompiler.find_and_preserve(html))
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
    end
  end

  describe 'variable interpolation' do
    let(:view) do
      Object.new.tap { |object| object.instance_variable_set(:@foo, '<IVAR>') }
    end

    let(:expected) do
      Haml::Template.new { source.dup }.render(view)
    end

    let(:rendered) do
      Hamli::Template.new { source }.render(view)
    end

    SyntaxSamples::INTERPOLATIONS.each_key do |template|
      context "with a variable in #{template.inspect}" do
        let(:source) do
          template
        end

        it 'renders the value like Haml' do
          expect(rendered).to eq(expected)
        end
      end
    end

    SyntaxSamples::LITERAL_TEXT.each do |template|
      context "without an interpolation in #{template.inspect}" do
        let(:source) do
          template
        end

        it 'renders the source like Haml' do
          expect(rendered).to eq(expected)
        end
      end
    end

    {
      'a %s b' => 'plain text',
      '%%p %s' => 'tag content',
      '%%p{a: 1}%s' => 'content after attributes',
      '== %s' => 'an interpolated line',
      '日本 %s 後' => 'multibyte text',
      "a %s |\n  b |" => 'multiline text',
      "%%p\r\n  a %s\r\n%%b c" => 'CRLF text',
      '/ <b> %s' => 'a comment',
      ":cdata\n  a %s\n  b" => 'a cdata filter',
      ":coffee\n  a = '%s'" => 'a coffee filter',
      ":css\n  a %s\n  b" => 'a css filter',
      ":escaped\n  a %s\n  b" => 'an escaped filter',
      ":javascript\n  a %s\n  b" => 'a javascript filter',
      ":markdown\n  a %s" => 'a markdown filter',
      ":plain\n  a %s\n\n%%b" => 'a plain filter',
      ":plain\r\n  a %s\r\n\r\n%%b" => 'a plain filter with CRLF',
      ":preserve\n  a %s\n  b" => 'a preserve filter',
      ":sass\n  .a\n    content: '%s'" => 'a sass filter',
      ":scss\n  .a { content: '%s'; }" => 'a scss filter'
    }.each do |template, place|
      (0..5).to_a.product(['#@foo', '#$PROGRAM_NAME', '#{"b"}']).each do |count, expression|
        it "renders #{count} backslashes before #{expression} in #{place} like Haml" do
          source = format(template, ('\\' * count) + expression)
          expect(Hamli::Template.new { source }.render(view)).to eq(Haml::Template.new { source.dup }.render(view))
        end
      end
    end

    [
      '/ a < b',
      '/ a < b #{1 + 1} > c',
      '/ a < b \#{1 + 1}',
      '/ a < b \#@@foo',
      '/ a \\\\ b',
      ":plain\n  a \\\#@@foo\n\n%b",
      ":plain\n  a \\\\ b\n\n%b",
      'a \\#b \\\\ #@foo\\\\\#{1 + 1}\\\\#{1 + 1} \\',
      '%p(title="a\nb")',
      "%p(title='a\\nb')",
      '%p(title="a\tb #{1 + 1}")',
      '%p(class="a\nb" id="\u3042")'
    ].each do |template|
      it "renders #{template.inspect} like Haml" do
        expect(Hamli::Template.new { template }.render(view)).to eq(Haml::Template.new { template.dup }.render(view))
      end
    end

    it 'escapes comment text next to an interpolation even without escape_html' do
      source = '/ <b> #@foo'
      expect(Hamli::Template.new(escape_html: false) { source }.render(view)).to eq(Haml::Template.new(escape_html: false) { source.dup }.render(view))
    end

    it 'keeps a variable as text next to an interpolation in an HTML attribute' do
      source = '%p(title="#@foo #{1 + 1}")'
      expect(Hamli::Template.new { source }.render(view)).to eq(Haml::Template.new { source.dup }.render(view))
    end
  end

  describe 'line endings' do
    ["\n", "\r\n"].each do |newline|
      context "with #{newline.inspect} line endings" do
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
      end
    end
  end
end
