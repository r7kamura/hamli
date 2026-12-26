# frozen_string_literal: true

require 'active_support/core_ext/string/output_safety'
require 'hamli/tilt'

RSpec.describe Hamli do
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

  it 'evaluates each expression once in order when merging dynamic attributes' do
    calls = []
    source = %q(%a(title='#{tick.call(1)} #{tick.call(2)}'){**attrs})
    tick = ->(value) { (calls << value).last }

    expect(render_rails(source, attrs: {}, tick:)).to eq(%(<a title="1 2"></a>\n))
    expect(calls).to eq([1, 2])
  end
end
