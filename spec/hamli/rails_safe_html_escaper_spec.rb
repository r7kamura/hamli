# frozen_string_literal: true

require 'active_support/core_ext/string/output_safety'

RSpec.describe Hamli::RailsSafeHtmlEscaper do
  describe '.call' do
    it 'escapes plain text' do
      expect(described_class.call('<b>&</b>')).to eq('&lt;b&gt;&amp;&lt;/b&gt;')
    end

    it 'preserves safe HTML' do
      expect(described_class.call('<b>&amp;</b>'.html_safe)).to eq('<b>&amp;</b>')
    end
  end
end
