# frozen_string_literal: true

require 'action_view'
require 'haml'
require 'haml/template'
require 'hamli/tilt'

RSpec.describe 'Hamli::Parser' do
  let(:view) do
    record_class = stub_const('Record', Struct.new(:id) { def to_key = [id] })
    Struct.new(:record).new(record_class.new(1))
  end

  def render(template_class, source)
    template_class.new { source }.render(view)
  rescue ScriptError, Haml::Error, Hamli::TemplateError
    :error
  end

  def render_each(template_class, attributes, newline)
    [
      '', ' |', '/', '/ |', ' 本文', ' x |', " x |\n  y |", " |\n  x |", " |\n  = 1 |", " |\n  \#{1} |", " |\n  %b x", "/ |\n  x |",
      '= 1', '= 1 |', "= 1 + |\n  2 |", "= [1, |\n  2,\n  3]", '!= "<" |', "! |\n  x |", ' | |', '|', "\t|", "\t本文"
    ].to_h do |content|
      source = "#{attributes}#{content}\n%q= __LINE__".gsub("\n", newline)
      [source, render(template_class, source)]
    end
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
    it "renders every kind of content after #{attributes.inspect} like Haml with #{newline.inspect} line endings" do
      expect(render_each(Hamli::Template, attributes, newline)).to eq(render_each(Haml::Template, attributes, newline))
    end
  end

  ["\n", "\r\n"].each do |newline|
    context "with #{newline.inspect} line endings" do
      let(:body) do
        lines = ['%p{a: "日", |', '  b: 2}(c="x |', '  y" |', '  )[record, |', '  :x] |', '  本文 |', '%q 後']
        Hamli.parse(lines.join(newline)).document.body
      end

      it 'keeps the original slices of joined attributes' do
        hash, html, reference = body.first.attributes

        expect(hash).to have_attributes(slice: "{a: \"日\", |#{newline}  b: 2}", ruby_source: '{a: "日", b: 2}')
        expect(html.attributes.first.value.slice).to eq("\"x |#{newline}  y\"")
        expect(reference.slice).to eq("[record, |#{newline}  :x]")
      end

      it 'keeps the original positions of the tag, its text and the next sibling' do
        tag, sibling = body

        expect(tag.location).to have_attributes(start_line: 1, end_line: 5, end_byte_column: 5)
        expect(tag.body.first.location).to have_attributes(slice: "|#{newline}  本文 |", start_line: 5, start_byte_column: 6)
        expect(sibling.location).to have_attributes(start_line: 7, start_byte_column: 0)
      end
    end
  end

  it 'switches from pipes to commas without consuming the next sibling' do
    result = Hamli.parse("= helper( |\n  one, |\n  two,\n  three)\n%p done")
    expect(result.errors).to be_empty
    expect(result.document.body.first.ruby_source).to eq('helper( one, two, three)')
    expect(result.document.body.last.name).to eq('p')
  end

  it 'resumes at the next sibling after both attribute parses fail' do
    result = Hamli.parse("%p.link( |\n  x=) |\n%footer")
    expect(result.errors.first.message).to eq('invalid attribute list')
    expect(result.document.body.map(&:slice)).to eq(['%p.link', '%footer'])
  end

  it 'separates the closing slash and its pipe' do
    result = Hamli.parse("%br{a: 1, |\n  b: 2}/ |\n%q")

    expect(result.errors).to be_empty
    expect(result.document.body.first.self_closing_location).to have_attributes(slice: '/', start_line: 2, start_byte_column: 7)
  end

  it 'rejects content joined to a self-closing tag' do
    expect(Hamli.parse("%br/ |\n  x |").errors.first.message).to eq('self-closing tag cannot have content')
  end

  it 'locates an invalid attribute after a joined line' do
    error = Hamli.parse("%p(a='1' |\n  ?) |").errors.first

    expect(error.message).to eq('invalid attribute list')
    expect(error.location).to have_attributes(start_line: 2, start_byte_column: 2)
  end
end
