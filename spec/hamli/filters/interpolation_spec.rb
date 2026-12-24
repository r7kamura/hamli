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

    %i[control output].each do |type|
      it "compiles interpolations nested in #{type} lines" do
        result = described_class.new.call([:hamli, type, false, 'foo do', [:hamli, :interpolate, 11, 15, '#{a}']])

        expect(result).to eq(
          [:hamli, type, false, 'foo do', [:multi, [:hamli, :position, 13, 14, [:hamli, :output, false, 'a', [:multi]]]]]
        )
      end
    end
  end
end
