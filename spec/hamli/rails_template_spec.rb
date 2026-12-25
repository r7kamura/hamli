# frozen_string_literal: true

require 'action_view'
require 'haml'
require 'haml/rails_template'
require 'hamli/rails'

RSpec.describe Hamli::RailsTemplate do
  def render(source, type: :hamli)
    ActionView::Base.with_empty_template_cache.empty.render(inline: source, type:)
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

  it 'does not escape the body of a link_to block again' do
    expect(render("= link_to '/x' do\n  %b hi")).to eq(%(<a href="/x"><b>hi</b>\n</a>))
  end

  {
    'a block containing a tag' => "= link_to '/x' do\n  %b hi",
    'a block containing escaped output' => "= content_tag :p do\n  = '<'",
    'a block with a parameter' => "= form_with url: '/x', authenticity_token: false do |form|\n  = form.text_field :name\n  %b hi",
    'a block with branches' => "= content_tag :p do\n  - if true\n    %b yes\n  - else\n    %b no",
    'nested blocks' => "%div\n  = content_tag :p do\n    = link_to '/x' do\n      %b hi\n  %i after"
  }.each do |description, source|
    it "renders #{description} like Haml" do
      expect(render(source)).to eq(render(source, type: :haml))
    end
  end
end
