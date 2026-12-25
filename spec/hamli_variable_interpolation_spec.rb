# frozen_string_literal: true

require 'haml'
require 'hamli/tilt'

RSpec.describe Hamli do
  let(:view) do
    Object.new.tap { |object| object.instance_variable_set(:@foo, '<IVAR>') }
  end

  let(:expected) do
    Haml::Template.new { source.dup }.render(view)
  end

  let(:rendered) do
    Hamli::Template.new { source }.render(view)
  end

  let(:interpolations) do
    described_class.parse(source).document.each_descendant(type: Hamli::InterpolationNode).to_a
  end

  {
    '#@foo' => ['#@foo'],
    '#@foo.bar' => ['#@foo'],
    '#@foo{a: 1}' => ['#@foo'],
    '%p #@foo' => ['#@foo'],
    '%p #$PROGRAM_NAME' => ['#$PROGRAM_NAME'],
    '%p #$0 #$1' => ['#$0', '#$1'],
    '%p 日本#@foo語#{1 + 1}#$PROGRAM_NAME' => ['#@foo', '#{1 + 1}', '#$PROGRAM_NAME'],
    '%p!#@foo' => ['#@foo'],
    '%p{a: 1}#@foo' => ['#@foo'],
    '%p<#@foo' => ['#@foo'],
    '== #@foo' => ['#@foo'],
    '! #@foo' => ['#@foo'],
    '!#@foo' => ['#@foo'],
    '\#@foo' => ['#@foo'],
    "a \#@foo |\n  b |" => ['#@foo'],
    "%p\r\n  \#@foo\r\n%b c" => ['#@foo'],
    '/ #@foo' => ['#@foo'],
    '%p{a: 1}##@foo' => ['#@foo'],
    '%p{a: 1}#{1 + 1}' => ['#{1 + 1}'],
    '%p(a)#{1 + 1}' => ['#{1 + 1}'],
    '%p<#{1 + 1}' => ['#{1 + 1}'],
    '.a>#{1 + 1}' => ['#{1 + 1}'],
    ":cdata\n  \#@foo" => ['#@foo'],
    ":coffee\n  a = '\#@foo'" => ['#@foo'],
    ":css\n  \#@foo" => ['#@foo'],
    ":escaped\n  \#@foo" => ['#@foo'],
    ":javascript\n  \#@foo" => ['#@foo'],
    ":plain\n  \#@foo" => ['#@foo'],
    ":preserve\n  \#@foo" => ['#@foo']
  }.each do |template, slices|
    context "with a variable in #{template.inspect}" do
      let(:source) do
        template
      end

      it 'renders the value like Haml' do
        expect(rendered).to eq(expected)
      end

      it 'locates each expression' do
        expect(interpolations.map(&:slice)).to eq(slices)
        expect(interpolations.map { |node| node.content_location.slice }).to eq(slices.map { |slice| slice.delete_prefix('#').delete_prefix('{').delete_suffix('}') })
      end
    end
  end

  [
    'a \#@foo',
    'a \#$PROGRAM_NAME',
    'a \#@@foo',
    '%div#@foo',
    '%div#@foo.bar text',
    '.a#@foo',
    '%p(title="#@foo")',
    '%p(title="#$PROGRAM_NAME")',
    '%p(title="\#@foo")',
    "%p(title='\#@foo')",
    "%p(title='\\\#@foo')",
    '/ \#@foo',
    ":erb\n  \#@foo",
    ":escaped\n  \\\#@foo",
    ":javascript\n  \\\#@foo"
  ].each do |template|
    context "without an interpolation in #{template.inspect}" do
      let(:source) do
        template
      end

      it 'renders the source like Haml' do
        expect(rendered).to eq(expected)
      end

      it 'has no interpolation node' do
        expect(interpolations).to be_empty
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
