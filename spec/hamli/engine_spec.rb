# frozen_string_literal: true

require 'hamli/tilt'

RSpec.describe Hamli::Engine do
  def render(source, **locals)
    Hamli::Template.new { source }.render(Object.new, locals)
  end

  it 'renders nested tags and escapes output' do
    source = "%ul\n  - items.each do |item|\n    %li.row{title: item}= item"

    expect(render(source, items: ['<&'])).to eq("<ul>\n<li class=\"row\" title=\"&lt;&amp;\">&lt;&amp;</li>\n</ul>\n")
  end

  it 'preserves evaluation order while sorting attributes' do
    calls = []
    source = '%a{title: (calls << 1; "one"), data: {z: (calls << 2; "two"), post_id: (calls << 3; "three")}}'

    expect(render(source, calls:)).to eq(%(<a data-post-id="three" data-z="two" title="one"></a>\n))
    expect(calls).to eq([1, 2, 3])
  end

  it 'keeps template locals intact' do
    source = "- _hamli_attribute_0 = 'en'\n%a{title: name, lang: _hamli_attribute_0}\n= _hamli_attribute_0"

    expect(render(source, name: 'x')).to eq(%(<a lang="en" title="x"></a>\nen\n))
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

  it 'rejects invalid indentation' do
    expect { described_class.new.call('  %a') }.to raise_error(ArgumentError, /Line 1/)
  end

  it 'supports the Tilt extension' do
    expect(Tilt['hamli']).to eq(Hamli::Template)
  end
end
