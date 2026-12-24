# frozen_string_literal: true

RSpec.describe Hamli::Filters::Interpolation do
  describe '#call' do
    it 'keeps the braces and source position of a hash literal' do
      text = '日本語 #{{a: 1}}'
      result = described_class.new.call([:hamli, :interpolate, 3, 3 + text.length, text])

      expect(result).to eq(
        [:multi, [:static, '日本語 '], [:hamli, :position, 9, 15, [:hamli, :output, false, '{a: 1}', [:multi]]]]
      )
    end
  end
end
