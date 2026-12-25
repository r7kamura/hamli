# frozen_string_literal: true

require 'hamli'
require 'open3'

RSpec.describe Hamli::RailsHelpers do
  def render(integration)
    program = <<~'RUBY'
      require 'action_view'
      require ARGV.fetch(0)
      view = ActionView::Base.with_empty_template_cache.empty
      source = <<~'HAML'
        = preserve("a\nb")
        = preserve do
          %p A
          %p B
        = find_and_preserve("<code>a\nb</code>")
        = find_and_preserve("<i>a\nb</i>", ["i"])
        = find_and_preserve do
          %pre A
        = find_and_preserve(["b"]) do
          %b B
        = capture_haml do
          %em C
        = capture_haml("D") do |value|
          %em= value
        = surround("<", ">") do
          %i E
        = surround("*") do
          %i F
        = surround("<b>".html_safe, "</b>".html_safe) do
          %i G
        = precede("<") do
          %i H
        = succeed(">") do
          %i I
      HAML
      print view.render(inline: source, type: ARGV.fetch(0).split('/').first.to_sym)
    RUBY
    output, error, status = Open3.capture3(RbConfig.ruby, '-Ilib', '-e', program, integration)
    expect(status).to be_success, error
    output
  end

  it 'renders like Haml without loading its helpers' do
    expect(render('hamli/rails')).to eq(render('haml/rails_template'))
  end
end
