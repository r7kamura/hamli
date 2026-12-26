# frozen_string_literal: true

require 'hamli'
require_relative '../support/preservation_samples'

RSpec.describe Hamli::Preserver do
  PreservationSamples::CASES.each do |content, preserved|
    it "converts #{content.inspect} inside pre, textarea and code in the ~ operator" do
      expect(described_class.call("<pre>#{content}</pre>")).to eq("<pre>#{preserved}</pre>")
      expect(described_class.call("<textarea rows=\"2\">#{content}</textarea>"))
        .to eq("<textarea rows=\"2\">#{preserved}</textarea>")
      expect(described_class.call("<code>#{content}</code>")).to eq("<code>#{preserved}</code>")
    end

    it "converts #{content.inspect} inside code in find_and_preserve" do
      expect(described_class.find_and_preserve("<code>#{content}</code>", described_class::DEFAULT_TAGS))
        .to eq("<code>#{preserved}</code>")
    end
  end

  describe '.call' do
    it 'matches uppercase pre, textarea and code tags' do
      expect(described_class.call("<PRE>a\nb</PRE>")).to eq('<PRE>a&#x000A;b</PRE>')
      expect(described_class.call("<TEXTAREA>a\nb</TEXTAREA>")).to eq('<TEXTAREA>a&#x000A;b</TEXTAREA>')
      expect(described_class.call("<CODE>a\nb</CODE>")).to eq('<CODE>a&#x000A;b</CODE>')
    end

    it 'leaves non-preserved tags and non-string values intact' do
      expect(described_class.call("<b>a\nb</b>")).to eq("<b>a\nb</b>")
      expect(described_class.call(13)).to eq('13')
      expect(described_class.call(nil)).to eq('')
    end
  end

  describe '.find_and_preserve' do
    it 'preserves custom string and symbol tags while leaving unmatched tags unchanged' do
      expect(described_class.find_and_preserve("<b>a\nb</b>", %w[b])).to eq('<b>a&#x000A;b</b>')
      expect(described_class.find_and_preserve("<b>a\nb</b>", [:b])).to eq('<b>a&#x000A;b</b>')
      expect(described_class.find_and_preserve("<b>a\nb</b>", described_class::DEFAULT_TAGS)).to eq("<b>a\nb</b>")
    end

    it 'matches tags with attributes and escapes regex metacharacters in tag names' do
      expect(described_class.find_and_preserve("<pre class=\"x\">a\nb</pre>", described_class::DEFAULT_TAGS))
        .to eq('<pre class="x">a&#x000A;b</pre>')
      expect(described_class.find_and_preserve("<a.b>a\nb</a.b>", ['a.b'])).to eq('<a.b>a&#x000A;b</a.b>')
      expect(described_class.find_and_preserve("<axb>a\nb</axb>", ['a.b'])).to eq("<axb>a\nb</axb>")
    end

    it 'handles empty tag lists, empty tag entries, and non-string inputs' do
      expect(described_class.find_and_preserve("<pre>a\nb</pre>", [])).to eq("<pre>a\nb</pre>")
      expect(described_class.find_and_preserve("<>a\nb</>", ['', 'pre'])).to eq("<>a\nb</>")
      expect(described_class.find_and_preserve("<>a\nb</>", ['pre', ''])).to eq("<>a\nb</>")
      expect(described_class.find_and_preserve(13, described_class::DEFAULT_TAGS)).to eq('13')
      expect(described_class.find_and_preserve(nil, described_class::DEFAULT_TAGS)).to eq('')
    end
  end
end
