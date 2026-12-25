# frozen_string_literal: true

require 'haml'
require 'hamli/tilt'

RSpec.describe Hamli::Preserver do
  {
    '' => '',
    "a\nb" => 'a&#x000A;b',
    "a\r\nb" => 'a&#x000A;b',
    "a\rb" => 'ab',
    "a\r\nb\rc\nd\r\n\re\n" => 'a&#x000A;bc&#x000A;d&#x000A;e',
    "a\nb\n" => 'a&#x000A;b',
    "a\r\nb\r\n" => 'a&#x000A;b',
    "a\rb\r" => 'ab',
    "a\n\r" => 'a&#x000A;',
    "\n" => '',
    "\r\n" => '',
    "\r" => '',
    "a\n\n" => 'a&#x000A;'
  }.each do |content, preserved|
    it "preserves #{content.inspect} like Haml" do
      expect(Hamli.const_get(:Helpers).preserve(content)).to eq(preserved)
      expect(Hamli.const_get(:Helpers).preserve(content)).to eq(Haml::Helpers.preserve(content))
    end

    it "converts #{content.inspect} inside pre and textarea in the ~ operator" do
      expect(described_class.call("<pre>#{content}</pre>")).to eq("<pre>#{preserved}</pre>")
      expect(described_class.call("<textarea rows=\"2\">#{content}</textarea>"))
        .to eq("<textarea rows=\"2\">#{preserved}</textarea>")
    end

    it "converts #{content.inspect} inside code in find_and_preserve" do
      expect(described_class.find_and_preserve("<code>#{content}</code>", described_class::DEFAULT_TAGS))
        .to eq("<code>#{preserved}</code>")
    end
  end

  it 'leaves code untouched in the ~ operator while find_and_preserve converts it' do
    html = "<code>a\nb</code>"
    template = Hamli::Template.new { '!~ html' }

    expect(template.render(Object.new, html:)).to eq("<code>a\nb</code>\n")
    expect(described_class.find_and_preserve(html, described_class::DEFAULT_TAGS))
      .to eq('<code>a&#x000A;b</code>')
  end

  it 'matches Haml find_and_preserve for pre, textarea and code' do
    html = "<pre>a\r\nb</pre><textarea>c\rd</textarea><code>e\nf\n</code>"

    expect(described_class.find_and_preserve(html, described_class::DEFAULT_TAGS))
      .to eq(Haml::Compiler::ScriptCompiler.find_and_preserve(html))
  end
end
