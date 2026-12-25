# frozen_string_literal: true

require 'action_view'
require 'hamli/rails'
require 'hamli/tilt'

RSpec.describe Hamli do
  def render(source, locals = {}, **options)
    Hamli::Template.new(**options) { source }.render(Object.new, locals)
  end

  def render_rails(source, **locals)
    ActionView::Base.with_empty_template_cache.empty.render(inline: source, type: :hamli, locals:)
  end

  {
    'a conditional comment' => ["/[if IE]\n  %p a\nb", "<!--[if IE]>\n<p>a</p>\n<![endif]-->\nb\n"],
    'a trimmed tag at the start of a branch' => ["a\n- if true\n  %b> c", 'a<b>c</b>'],
    'an empty else' => ["- if false\n  a\n- else\nb", "b\n"],
    'code content without extra newlines' => ["%code\n  a\n  b", "<code>a\nb</code>\n"],
    'quotes in a literal' => [%q(= "'>\""), "&#39;&gt;&quot;\n"]
  }.each do |name, (source, html)|
    it "renders #{name}" do
      expect(render(source)).to eq(html)
    end
  end

  it 'keeps safe HTML outside Rails' do
    expect(render('= html', { html: '<b>&</b>'.html_safe })).to eq("<b>&</b>\n")
  end

  it 'does not escape interpolated strings when escape_html is false' do
    expect(render('= "<#{value}>"', { value: '&' }, escape_html: false)).to eq("<&>\n")
  end

  it 'evaluates attributes and interpolations once in order in Rails' do
    calls = []
    tick = ->(value) { (calls << value).last }
    source = '%p{a: tick.call(1), b: tick.call(2)}= "#{tick.call(3)}<#{tick.call(4)}"'

    expect(render_rails(source, tick:)).to eq(%(<p a="1" b="2">3&lt;4</p>\n))
    expect(calls).to eq([1, 2, 3, 4])
  end

  it 'keeps line numbers after multiline attributes in a branch' do
    source = "- if true\n  %p{a: 1 + 1,\n    b: 2 + 2}\n  = __LINE__"

    expect(render(source)).to eq(%(<p a="2" b="4"></p>\n4\n))
  end

  it 'separates the buffers of nested output blocks' do
    wrap = ->(&block) { "[#{block.call}]" }
    source = "!= wrap.call do\n  a\n  != wrap.call do\n    b\n  c"

    expect(render(source, { wrap: })).to eq("[a\n[b\n]c\n]")
  end
end
