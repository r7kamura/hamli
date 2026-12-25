# frozen_string_literal: true

require 'hamli/tilt'

RSpec.describe Hamli::Compiler do
  def render(source, **locals)
    Hamli::Template.new { source }.render(Object.new, locals)
  end

  it 'renders multiline static attributes as a single literal' do
    source = "%div{title: 'hi',\n  id: 'main',\n  class: 'card'}"

    expect(Hamli.compile(source)).to eq(Hamli.compile('.card#main{title: "hi"}'))
  end

  it 'folds single-quoted HTML attributes containing quoted literals' do
    source = %q(%a(title='#{'Hi'} #{"<&"}'))

    expect(Hamli.compile(source)).to eq(Hamli.compile("%a(title='Hi <&')"))
    expect(render(source)).to eq(%(<a title="Hi &lt;&amp;"></a>\n))
  end

  it 'folds nested class and id arrays and data attributes' do
    source = '%div{class: [:card, nil, [:card, false, "primary"]], id: [:item, 3], data: {page: 2}}'

    expect(Hamli.compile(source)).not_to include('AttributeRenderer')
    expect(render(source)).to eq(%(<div class="card primary" data-page="2" id="item_3"></div>\n))
  end

  it 'folds nested static data hashes' do
    source = '%p{data: {post: {item_id: 3, label: "<&"}}}'

    expect(Hamli.compile(source)).not_to include('AttributeRenderer')
    expect(render(source)).to eq(%(<p data-post-item-id="3" data-post-label="&lt;&amp;"></p>
))
  end

  it 'folds literal scripts without treating arbitrary Ruby as static' do
    expect(Hamli.compile('%span= 1')).to eq(Hamli.compile('%span 1'))
    expect(render('%p= "<&"')).to eq("<p>&lt;&amp;</p>\n")
    expect(render('%p!= "<&"')).to eq("<p><&</p>\n")
  end

  it 'escapes static and dynamic fragments exactly once' do
    source = '%span= "a&#{9000}#{name}<"'

    expect(Hamli.compile(source)).to include('a&amp;9000')
    expect(render(source, name: '<&')).to eq("<span>a&amp;9000&lt;&amp;&lt;</span>\n")
  end

  it 'folds recursively interpolated attributes' do
    source = '%input{value: "#{ "n#{1}#{name}" }"}'

    expect(Hamli.compile(source)).to include('value=\"n1')
    expect(render(source, name: '<&')).to eq(%(<input value="n1&lt;&amp;">\n))
  end

  it 'preserves evaluation order in dynamic arrays and strings' do
    calls = []
    source = '%p{title: "#{calls << 1; 1}#{calls << 2; 2}", class: [:a, (calls << 3; :b)]}'

    expect(render(source, calls:)).to eq(%(<p class="a b" title="12"></p>\n))
    expect(calls).to eq([1, 2, 3])
  end

  it 'preserves line numbers when multiline attributes contain Ruby expressions' do
    expect(render("%p{a: 1,\n  b: __LINE__}\n= __LINE__")).to eq(%(<p a="1" b="2"></p>\n3\n))
  end

  it 'preserves trailing spaces before a whitespace control marker' do
    expect(render("= 'hello '\n%br>")).to eq('hello <br>')
  end
end
