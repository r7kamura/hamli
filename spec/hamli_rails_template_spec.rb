# frozen_string_literal: true

require 'action_view'
require 'haml'
require 'haml/rails_template'
require 'hamli/rails'
require 'fileutils'
require 'tmpdir'

RSpec.describe Hamli do
  def render(source, type: :hamli)
    ActionView::Base.with_empty_template_cache.empty.render(inline: source, type:)
  end

  context 'with escaped values' do
    let(:source) do
      <<~'HAML'
        - values.each do |value|
          %p= value.call
          %p a#{value.call}b
        - content_for :side do
          - values.reverse_each do |value|
            %b= value.call
      HAML
    end

    def render_values(type)
      calls = []
      values = [nil, 'plain', '<b>&</b>'.html_safe, %q(<&"'), 1].map { |value| -> { value.tap { calls << value } } }
      view = ActionView::Base.with_empty_template_cache.empty
      body = view.render(inline: source, type:, locals: { values: })
      side = view.content_for(:side)
      [body, body.html_safe?, side, side.html_safe?, calls]
    end

    it 'keeps output, HTML safety and evaluation order like Haml' do
      expect(render_values(:hamli)).to eq(render_values(:haml))
    end

    it 'evaluates each expression once' do
      expect(render_values(:hamli).last.size).to eq(15)
    end
  end

  context 'with nested captures' do
    let(:view) do
      ActionView::Base.with_empty_template_cache.empty
    end

    let(:safe_source) do
      <<~'HAML'
        - content_for :side do
          = link_to '/' do
            = "A#{'<b>'.html_safe}#{'&'}"
        %p main
      HAML
    end

    let(:raising_source) do
      <<~HAML
        - begin
          - content_for :side do
            = link_to '/' do
              partial
              - raise
        - rescue
          recovered
        %p after
      HAML
    end

    it 'keeps captured safe HTML in content_for' do
      expect(view.render(inline: safe_source, type: :hamli)).to eq("<p>main</p>\n")
      expect(view.content_for(:side)).to eq(%(<a href="/">A<b>&amp;\n</a>))
    end

    it 'returns to the parent buffer after a nested capture raises' do
      parent = view.output_buffer

      expect(view.render(inline: raising_source, type: :hamli)).to eq("recovered\n<p>after</p>\n")
      expect(view.content_for(:side)).to be_nil
      expect(view.output_buffer).to equal(parent)
    end
  end

  %w[!~ &~ ~].each do |operator|
    it "renders #{operator} blocks with safe HTML like Haml" do
      source = "#{operator} content_tag :div do\n  %pre\n    A\n    B\n  %textarea\n    C\n    D\n  = '<&'"

      expect(render(source)).to eq(render(source, type: :haml))
    end
  end

  it 'keeps html_safe values passed to &= unescaped' do
    expect(render("&= '<b>&</b>'.html_safe")).to eq("<b>&</b>\n")
  end

  it 'escapes plain values passed to &=' do
    expect(render("&= '<b>&</b>'")).to eq("&lt;b&gt;&amp;&lt;/b&gt;\n")
  end

  it 'does not escape the body of a link_to block again' do
    expect(render("= link_to '/x' do\n  %b hi")).to eq(%(<a href="/x"><b>hi</b>\n</a>))
  end

  {
    'after an assignment' => '  - x = 1',
    'after plain text' => '  before',
    'after a static tag' => '  %u ok',
    'at the start of the block' => nil
  }.each do |position, prefix|
    { 'CRLF' => "\r\n", 'LF' => "\n" }.each do |ending, newline|
      it "matches Haml when an attribute raises #{position} with #{ending}" do
        source = ['= content_tag :b do', prefix, '  %i{x: raise}', '- rescue', '  recovered'].compact.join(newline)

        expect(render(source)).to eq(render(source, type: :haml))
      end
    end
  end

  {
    'a block containing a tag' => "= link_to '/x' do\n  %b hi",
    'a block containing escaped output' => "= content_tag :p do\n  = '<'",
    'a block that calls concat inside an attribute' => "= content_tag :b do\n  %i{x: (concat 'C'; 'v')}",
    'a block that rescues a failing attribute splat' => "= content_tag :b do\n  %i{**raise}\n- rescue\n  recovered",
    'a block with a parameter' => "= form_with url: '/x', authenticity_token: false do |form|\n  = form.text_field :name\n  %b hi",
    'a block with branches' => "= content_tag :p do\n  - if true\n    %b yes\n  - else\n    %b no",
    'nested blocks' => "%div\n  = content_tag :p do\n    = link_to '/x' do\n      %b hi\n  %i after"
  }.each do |description, source|
    it "renders #{description} like Haml" do
      expect(render(source)).to eq(render(source, type: :haml))
    end
  end

  def bad_template_error
    Dir.mktmpdir do |directory|
      FileUtils.mkdir_p(File.join(directory, 'pages'))
      path = File.join(directory, 'pages/bad.html.hamli')
      File.write(path, "%div\n  %p\n %b")
      lookup_context = ActionView::LookupContext.new([directory])
      view = ActionView::Base.with_empty_template_cache.new(lookup_context, {}, nil)
      begin
        view.render(template: 'pages/bad')
      rescue ActionView::Template::Error => e
        return [path, e, e.annotated_source_code]
      end
    end
  end

  it 'reports a syntax error with the template filename and line once' do
    path, error, annotated_source_code = bad_template_error
    expect(error.message).to eq("#{path}:3: unexpected indentation")
    expect(error.message.scan(path).size).to eq(1)
    expect(error).to have_attributes(file_name: path, line_number: '3')
    expect(annotated_source_code.join).to include('3:  %b')
  end

  it 'keeps the Hamli syntax error as the cause' do
    path, error, = bad_template_error
    expect(error.cause).to be_a(Hamli::TemplateError)
    expect(error.cause).to have_attributes(filename: path, line: 3, location: have_attributes(start_line: 3))
  end

  it 'evaluates attributes and interpolations once in order in Rails' do
    calls = []
    tick = ->(value) { (calls << value).last }
    source = '%p{a: tick.call(1), b: tick.call(2)}= "#{tick.call(3)}<#{tick.call(4)}"'

    expect(ActionView::Base.with_empty_template_cache.empty.render(inline: source, type: :hamli, locals: { tick: })).to eq(%(<p a="1" b="2">3&lt;4</p>\n))
    expect(calls).to eq([1, 2, 3, 4])
  end
end
