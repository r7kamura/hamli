# frozen_string_literal: true

require 'action_view'
require 'hamli/rails'
require 'hamli/tilt'
require_relative 'support/template_rendering'

RSpec.describe Hamli do
  include TemplateRendering

  def rails_compile(source)
    described_class.compile(source, rails: true)
  end

  def rails_render(source)
    ActionView::Base.empty.instance_eval(rails_compile(source), 'show.haml', 1).to_s
  end

  def template_line(source)
    Hamli::Template.new('show.haml', 1) { source }.render.scan(/\d+/).last.to_i
  end

  it 'reports a Rails exception on the original line when an interpolated string contains #' do
    source = '%p #{ "#".upcase } #{raise "demo"}'

    expect(rails_compile(source)).to include('( "#".upcase )')
    expect { rails_render(source) }.to raise_error(RuntimeError, 'demo') do |error|
      expect(error.backtrace_locations.first).to have_attributes(path: 'show.haml', lineno: 1)
    end
  end

  it 'keeps body text, the next tag, and __LINE__ when an interpolated string contains #' do
    expect(rails_render('%p #{ "#".upcase } body')).to eq("<p># body</p>\n")
    expect(render("%p \#{ \"#\".upcase } body\n%span next")).to eq("<p># body</p>\n<span>next</span>\n")
    expect(template_line('%p #{ "#".upcase } #{__LINE__}')).to eq(1)
  end

  it 'keeps the same line number when an interpolated regexp contains #' do
    source = '%p #{ /#/.source } #{__LINE__}'

    expect(rails_compile(source)).to include('( /#/.source )')
    expect(rails_render(source)).to eq("<p># 1</p>\n")
    expect(template_line(source)).to eq(1)
  end

  it 'keeps the next tag when an interpolated regexp contains #' do
    expect(render("%p \#{ /#/.source } body\n%span next")).to eq("<p># body</p>\n<span>next</span>\n")
  end

  it 'omits the extra newline for an output string that Literal.parse already analyzed' do
    source = "= \"#\".upcase\n%span= __LINE__"

    expect(rails_compile(source)).to include('("#".upcase)')
    expect(rails_render(source)).to eq("#\n<span>2</span>\n")
    expect(template_line(source)).to eq(2)
  end

  it 'keeps a newline after a real trailing comment on an output line' do
    source = "= \"ok\" # comment\n%span next\n= __LINE__"

    expect(rails_compile(source)).to include("(\"ok\" # comment\n)")
    expect(rails_render(source)).to eq("ok\n<span>next</span>\n3\n")
    expect(render(source)).to eq("ok\n<span>next</span>\n3\n")
  end

  it 'keeps later silent script code outside a trailing comment' do
    source = "- value = \"ok\" # comment\n= value\n%span next"

    expect(rails_compile(source)).to include("value = \"ok\" # comment\n")
    expect(rails_render(source)).to eq("ok\n<span>next</span>\n")
    expect(render(source)).to eq("ok\n<span>next</span>\n")
  end

  it 'keeps a control keyword outside a trailing comment' do
    source = "- if true # comment\n  %p yes\n%span next"

    expect(rails_compile(source)).to include("if true # comment\n")
    expect(rails_render(source)).to eq("<p>yes</p>\n<span>next</span>\n")
    expect(render(source)).to eq("<p>yes</p>\n<span>next</span>\n")
  end

  it 'keeps division with a trailing comment as division in an output line' do
    source = "- a = 6\n= a /2 # half\n%span next"

    expect(rails_compile(source)).to include("a /2 # half\n")
    expect(rails_render(source)).to eq("3\n<span>next</span>\n")
    expect(render(source)).to eq("3\n<span>next</span>\n")
  end

  it 'keeps division with a trailing comment as division in a silent script' do
    source = "- a = 6\n- x = a /2 # half\n%span= x"

    expect(rails_compile(source)).to include("x = a /2 # half\n")
    expect(rails_render(source)).to eq("<span>3</span>\n")
    expect(render(source)).to eq("<span>3</span>\n")
  end

  it 'keeps v1 newlines for an output regexp that was not analyzed before generation' do
    source = "= /#/.source\n%span= __LINE__"

    expect(rails_compile(source)).to include("/#/.source\n")
    expect(rails_render(source)).to eq("#\n<span>2</span>\n")
    expect(template_line(source)).to eq(2)
  end

  it 'keeps v1 newlines for a silent script string that was not analyzed before generation' do
    source = "- x = \"#\".upcase\n%span= [x,__LINE__].join"

    expect(rails_compile(source)).to include("x = \"#\".upcase\n")
    expect(rails_render(source)).to eq("<span>#2</span>\n")
    expect(render(source)).to eq("<span>#2</span>\n")
  end

  it 'renders a hash attribute whose string contains #' do
    source = "%p{title: \"#\".upcase} body\n%span= __LINE__"

    expect(rails_render(source)).to eq("<p title=\"#\">body</p>\n<span>2</span>\n")
    expect(render(source)).to eq("<p title=\"#\">body</p>\n<span>2</span>\n")
  end

  it 'renders an HTML attribute interpolation whose string contains #' do
    source = "%p(title=\"\#{ \"#\".upcase }\") body\n%span= __LINE__"

    expect(rails_render(source)).to eq("<p title=\"#\">body</p>\n<span>2</span>\n")
    expect(render(source)).to eq("<p title=\"#\">body</p>\n<span>2</span>\n")
  end

  it 'keeps __LINE__ after a hash attribute and an interpolated string that contain #' do
    source = '%p{title: /#/.source} #{ "#".upcase } #{__LINE__}'

    expect(rails_render(source)).to eq("<p title=\"#\"># 1</p>\n")
    expect(template_line(source)).to eq(1)
  end

  it 'keeps filter interpolation line numbers when a string contains #' do
    source = ":plain\n  \#{ \"#\".upcase } \#{__LINE__}"

    expect(rails_compile(source)).to include('( "#".upcase )')
    expect(rails_render(source)).to eq("# 2\n\n")
    expect(template_line(source)).to eq(2)
  end
end
