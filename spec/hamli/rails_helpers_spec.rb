# frozen_string_literal: true

require 'hamli'
require 'json'
require 'open3'

RSpec.describe 'Hamli::RailsHelpers' do
  def probe(*integrations)
    program = <<~'RUBY'
      require 'action_view'
      require 'json'
      ARGV.each { |integration| require integration }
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

      def attempt
        yield.to_s
      rescue StandardError => e
        "#{e.class}: #{e.message}"
      end

      result = {
        'owners' => %i[capture_haml find_and_preserve precede preserve succeed surround].to_h do |name|
          [name.to_s, view.method(name).owner.to_s]
        end,
        'handlers' => {
          'haml' => ActionView::Template.handler_for_extension(:haml)&.class&.name,
          'hamli' => ActionView::Template.handler_for_extension(:hamli)&.class&.name
        },
        'render_haml' => attempt { view.render(inline: source, type: :haml) },
        'render_hamli' => attempt { view.render(inline: source, type: :hamli) },
        'direct' => {
          'capture_haml_argument' => attempt { view.capture_haml('D') { |value| value } },
          'capture_keyword_argument' => attempt { view.capture(key: 'v') { |key:| key } },
          'capture_haml_keyword_argument' => attempt { view.capture_haml(key: 'v') { |key:| key } },
          'find_and_preserve_uppercase_tag' => attempt { view.find_and_preserve("<PRE>a\nb</PRE>") },
          'find_and_preserve_custom_tag' => attempt { view.find_and_preserve("<i>a\nb</i>", ['i']) }
        }
      }
      print JSON.generate(result)
    RUBY
    output, error, status = Open3.capture3(RbConfig.ruby, '-Ilib', '-e', program, *integrations)
    expect(status).to be_success, error
    JSON.parse(output)
  end

  it 'renders like Haml without loading its helpers' do
    expect(probe('hamli/rails')['render_hamli']).to eq(probe('haml/rails_template')['render_haml'])
  end

  it 'provides its own helpers when Haml is not loaded' do
    result = probe('hamli/rails')

    expect(result['owners'].values.uniq).to eq(['Hamli::RailsHelpers'])
    expect(result['handlers']['hamli']).to eq('Hamli::RailsTemplate')
    expect(result['handlers']['haml']).not_to eq('Haml::RailsTemplate')
    expect(result['direct']['capture_haml_keyword_argument']).to eq(result['direct']['capture_keyword_argument'])
  end

  def expect_haml_helpers_to_take_precedence(integrations)
    result = probe(*integrations)
    haml_result = probe('haml/rails_template')
    hamli_result = probe('hamli/rails')

    expect(result['owners'].values.uniq).to eq(['Haml::RailsHelpers'])
    expect(result['handlers']).to eq('haml' => 'Haml::RailsTemplate', 'hamli' => 'Hamli::RailsTemplate')
    expect(result['render_haml']).to eq(haml_result['render_haml'])
    expect(result['render_hamli']).to eq(hamli_result['render_hamli'])
    expect(result['direct']).to eq(haml_result['direct'])
  end

  [%w[haml/rails_template hamli/rails], %w[hamli/rails haml/rails_template]].each do |integrations|
    it "keeps Haml's helpers when loaded as #{integrations.join(' then ')}" do
      expect_haml_helpers_to_take_precedence(integrations)
    end
  end
end
