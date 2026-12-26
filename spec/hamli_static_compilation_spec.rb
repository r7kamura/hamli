# frozen_string_literal: true

require_relative 'support/template_rendering'

RSpec.describe Hamli do
  include TemplateRendering

  it 'initializes the buffer without appending the static body' do
    expect(described_class.compile("%p #{'日本語' * 1000}")).not_to include('<<')
  end

  [
    ['Hi', 'Hi'],
    ['日本語' * 1000, '日本語' * 1000],
    ['Hi #{name}', 'Hi &lt;']
  ].each do |body, expected|
    it "returns independent mutable strings for #{body.size} characters" do
      template = Hamli::Template.new { "%p #{body}" }
      first = template.render(Object.new, name: '<')

      expect(first).to eq("<p>#{expected}</p>\n")
      first << '!'
      expect(template.render(Object.new, name: '<')).to eq("<p>#{expected}</p>\n")
    end
  end

  it 'renders multiline static attributes as a single literal' do
    source = <<~HAML.chomp
      %div{title: 'hi',
        id: 'main',
        class: 'card'}
    HAML

    expect(described_class.compile(source)).to eq(described_class.compile('.card#main{title: "hi"}'))
  end

  it 'folds single-quoted HTML attributes containing quoted literals' do
    source = %q(%a(title='#{'Hi'} #{"<&"}'))

    expect(described_class.compile(source)).to eq(described_class.compile("%a(title='Hi <&')"))
    expect(render(source)).to eq(%(<a title="Hi &lt;&amp;"></a>\n))
  end

  it 'folds nested class and id arrays and data attributes' do
    source = '%div{class: [:card, nil, [:card, false, "primary"]], id: [:item, 3], data: {page: 2}}'

    expect(described_class.compile(source)).not_to include('AttributeRenderer')
    expect(render(source)).to eq(%(<div class="card primary" data-page="2" id="item_3"></div>\n))
  end

  it 'folds nested static data hashes' do
    source = '%p{data: {post: {item_id: 3, label: "<&"}}}'

    expect(described_class.compile(source)).not_to include('AttributeRenderer')
    expect(render(source)).to eq(%(<p data-post-item-id="3" data-post-label="&lt;&amp;"></p>
))
  end

  it 'folds literal scripts without treating arbitrary Ruby as static' do
    expect(described_class.compile('%span= 1')).to eq(described_class.compile('%span 1'))
    expect(render('%p= "<&"')).to eq("<p>&lt;&amp;</p>\n")
    expect(render('%p!= "<&"')).to eq("<p><&</p>\n")
  end

  it 'escapes static and dynamic fragments exactly once' do
    source = '%span= "a&#{9000}#{name}<"'

    expect(described_class.compile(source)).to include('a&amp;9000')
    expect(render(source, name: '<&')).to eq("<span>a&amp;9000&lt;&amp;&lt;</span>\n")
  end

  it 'folds recursively interpolated attributes' do
    source = '%input{value: "#{ "n#{1}#{name}" }"}'

    expect(described_class.compile(source)).to include('value=\"n1')
    expect(render(source, name: '<&')).to eq(%(<input value="n1&lt;&amp;">\n))
  end

  it 'preserves evaluation order in dynamic arrays and strings' do
    calls = []
    source = '%p{title: "#{calls << 1; 1}#{calls << 2; 2}", class: [:a, (calls << 3; :b)]}'

    expect(render(source, calls:)).to eq(%(<p class="a b" title="12"></p>\n))
    expect(calls).to eq([1, 2, 3])
  end

  it 'preserves line numbers when multiline attributes contain Ruby expressions' do
    expect(render(<<~HAML.chomp)).to eq(%(<p a="1" b="2"></p>\n3\n))
      %p{a: 1,
        b: __LINE__}
      = __LINE__
    HAML
  end

  it 'preserves trailing spaces before a whitespace control marker' do
    expect(render(<<~HAML.chomp)).to eq('hello <br>')
      = 'hello '
      %br>
    HAML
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

  it 'merges literal classes and ids into shorthand attributes' do
    expect(described_class.compile(".card#top{class: ['wide', nil], id: nil}")).to include('<div class=\"card wide\" id=\"top\"></div>')
  end
end
