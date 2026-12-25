# frozen_string_literal: true

require 'action_view'
require 'haml'
require 'haml/rails_template'
require 'hamli/rails'

RSpec.describe Hamli::RailsTemplate do
  def render(source, type: :hamli)
    ActionView::Base.with_empty_template_cache.empty.render(inline: source, type:)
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
