# frozen_string_literal: true

require 'haml'
require_relative 'support/preservation_samples'
require_relative 'support/template_rendering'

RSpec.describe Hamli do
  include TemplateRendering

  PreservationSamples::CASES.each do |content, preserved|
    it "preserves #{content.inspect} like Haml" do
      expect(described_class.const_get(:Helpers).preserve(content)).to eq(preserved)
      expect(described_class.const_get(:Helpers).preserve(content)).to eq(Haml::Helpers.preserve(content))
    end
  end

  it 'leaves code untouched in the ~ operator while find_and_preserve converts it' do
    html = "<code>a\nb</code>"
    template = Hamli::Template.new { '!~ html' }

    expect(template.render(Object.new, html:)).to eq("<code>a\nb</code>\n")
    expect(Hamli::Preserver.find_and_preserve(html, Hamli::Preserver::DEFAULT_TAGS))
      .to eq('<code>a&#x000A;b</code>')
  end

  it 'matches Haml find_and_preserve for pre, textarea and code' do
    html = "<pre>a\r\nb</pre><textarea>c\rd</textarea><code>e\nf\n</code>"

    expect(Hamli::Preserver.find_and_preserve(html, Hamli::Preserver::DEFAULT_TAGS))
      .to eq(Haml::Compiler::ScriptCompiler.find_and_preserve(html))
  end

  it 'removes only the final newline inside pre and textarea in unescaped preserve output' do
    html = "<pre>\n  a\n\n</pre>\n<textarea rows=\"2\">b\r\n  c\r\n</textarea>"

    expect(render('!~ html', html:)).to eq(%(<pre>&#x000A;  a&#x000A;</pre>\n<textarea rows="2">b&#x000A;  c</textarea>\n))
  end

  %w[!~ &~ ~].each do |operator|
    [false, true].each do |escape_html|
      it "renders #{operator} blocks like Haml with escape_html: #{escape_html}" do
        source = "- def self.wrap = yield\n#{operator} wrap do\n  %b x\n  != html"
        html = "<pre>a\nb\n</pre><textarea>c\r\nd\r\n</textarea>"

        expect(Hamli::Template.new(escape_html:) { source }.render(Object.new, html:))
          .to eq(Haml::Template.new(escape_html:) { source }.render(Object.new, html:))
      end
    end

    it "rejects #{operator} blocks on the same line as a tag" do
      expect { described_class.compile("%p#{operator} helper do\n  child") }.to raise_error(Hamli::UnsupportedFeatureError)
    end
  end
end
