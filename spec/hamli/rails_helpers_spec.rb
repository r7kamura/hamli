# frozen_string_literal: true

require 'hamli/rails_helpers'

RSpec.describe Hamli::RailsHelpers do
  subject(:helper) do
    Object.new.extend(described_class)
  end

  describe '#find_and_preserve' do
    it 'preserves newlines inside uppercase tags' do
      expect(helper.find_and_preserve("<PRE>a\nb</PRE>")).to eq('<PRE>a&#x000A;b</PRE>')
      expect(helper.find_and_preserve("<TEXTAREA>a\nb</TEXTAREA>")).to eq('<TEXTAREA>a&#x000A;b</TEXTAREA>')
      expect(helper.find_and_preserve("<CODE>a\nb</CODE>")).to eq('<CODE>a&#x000A;b</CODE>')
    end

    it 'preserves newlines inside mixed-case tags' do
      expect(helper.find_and_preserve("<Pre>a\nb</Pre>")).to eq('<Pre>a&#x000A;b</Pre>')
      expect(helper.find_and_preserve("<TextArea>a\nb</TextArea>")).to eq('<TextArea>a&#x000A;b</TextArea>')
      expect(helper.find_and_preserve("<Code>a\nb</Code>")).to eq('<Code>a&#x000A;b</Code>')
    end

    it 'preserves newlines inside lowercase tags' do
      expect(helper.find_and_preserve("<pre>a\nb</pre>")).to eq('<pre>a&#x000A;b</pre>')
      expect(helper.find_and_preserve("<textarea>a\nb</textarea>")).to eq('<textarea>a&#x000A;b</textarea>')
      expect(helper.find_and_preserve("<code>a\nb</code>")).to eq('<code>a&#x000A;b</code>')
    end

    it 'preserves newlines inside custom tags regardless of case' do
      expect(helper.find_and_preserve("<B>a\nb</B>", ['b'])).to eq('<B>a&#x000A;b</B>')
      expect(helper.find_and_preserve("<b>a\nb</b>", ['B'])).to eq('<b>a&#x000A;b</b>')
      expect(helper.find_and_preserve("<I>a\nb</I>", [:i])).to eq('<I>a&#x000A;b</I>')
    end

    it 'leaves content unchanged when the tag list is empty' do
      expect(helper.find_and_preserve("<PRE>a\nb</PRE>", [])).to eq("<PRE>a\nb</PRE>")
      expect(helper.find_and_preserve("<pre>a\nb</pre>", [])).to eq("<pre>a\nb</pre>")
    end

    it 'leaves unmatched tags unchanged' do
      expect(helper.find_and_preserve("<B>a\nb</B>")).to eq("<B>a\nb</B>")
      expect(helper.find_and_preserve("<i>a\nb</i>", ['b'])).to eq("<i>a\nb</i>")
    end
  end
end
