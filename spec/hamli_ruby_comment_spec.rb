# frozen_string_literal: true

require 'action_view'
require 'hamli/rails'
require 'hamli/tilt'
require_relative 'support/template_rendering'

RSpec.describe Hamli do
  include TemplateRendering

  def rails_eval(source)
    ActionView::Base.empty.instance_eval(described_class.compile(source, rails: true), 'show.haml', 1).to_s
  end

  def template_line(source)
    Hamli::Template.new('show.haml', 1) { source }.render.scan(/\d+/).last.to_i
  end

  it 'reports a Rails exception on the original line when a string contains #' do
    source = %(%p \#{ "#".upcase } \#{raise "demo"})

    expect { ActionView::Base.empty.instance_eval(described_class.compile(source, rails: true), 'show.haml', 1) }.to raise_error(RuntimeError, 'demo') do |error|
      expect(error.backtrace_locations.first).to have_attributes(path: 'show.haml', lineno: 1)
    end
  end

  it 'renders body text and the next tag when a string contains #' do
    source = %(%p \#{ "#".upcase } body\n%span next)

    expect(rails_eval(source)).to eq("<p># body</p>\n<span>next</span>\n")
    expect(render(source)).to eq("<p># body</p>\n<span>next</span>\n")
  end

  it 'keeps body and next tag line numbers when a string contains #' do
    expect(template_line(%(\#{ "#".upcase } \#{__LINE__}))).to eq(1)
    expect(template_line(%(%p \#{ "#" }\n%span \#{__LINE__}))).to eq(2)
    expect(template_line(%(%p \#{ "#" }\#{ "#" }\n= __LINE__))).to eq(2)
  end

  it 'keeps the next line number when a silent script string contains #' do
    source = <<~HAML
      - label = "#"
      = __LINE__
    HAML

    expect(template_line(source)).to eq(2)
    expect(render(%(- label = "#"\n= label))).to eq("#\n")
  end

  it 'does not let a trailing comment swallow the rest of an output line' do
    source = <<~HAML
      = "ok" # comment
      %span next
    HAML

    expect(render(source)).to eq("ok\n<span>next</span>\n")
    expect(rails_eval(source)).to eq("ok\n<span>next</span>\n")
  end

  it 'does not let a trailing comment swallow later silent script code' do
    source = <<~HAML
      - value = "ok" # comment
      = value
      %span next
    HAML

    expect(render(source)).to eq("ok\n<span>next</span>\n")
  end

  it 'does not let a trailing comment swallow a control keyword' do
    source = <<~HAML
      - if true # comment
        %p yes
      %span next
    HAML

    expect(render(source)).to eq("<p>yes</p>\n<span>next</span>\n")
  end

  it 'renders an output line that is only a Ruby comment' do
    expect(render("= # comment\n%p after")).to eq("\n<p>after</p>\n")
  end

  it 'keeps the next tag line number after a trailing comment' do
    source = <<~HAML
      = "ok" # comment
      = __LINE__
    HAML

    expect(template_line(source)).to eq(2)
  end
end
