# frozen_string_literal: true

require 'hamli'

RSpec.describe Hamli::ControlNode do
  def control(source)
    Hamli.parse("- #{source}").document.body.first
  end

  describe '#case_statement?' do
    ['case', 'case value', 'result = case value', 'result ||= case value', 'x[0]=case value', 'x.y = case value'].each do |source|
      it "recognizes #{source}" do
        expect(control(source)).to be_case_statement
      end
    end

    ['"x = case value"', '# x = case value', 'case?', 'case_name', 'x = "case"', 'x = cases', 'x == case value'].each do |source|
      it "ignores #{source}" do
        expect(control(source)).not_to be_case_statement
      end
    end
  end

  describe '#continuation?' do
    ['else', 'elsif ready', 'ensure', 'in Integer', 'rescue Error', 'when 1'].each do |source|
      it "recognizes #{source} without a preceding branch" do
        expect(control(source)).to be_continuation
      end
    end

    ['"else"', 'elsewhere', 'elsif_flag', 'ensure!', 'in?', 'include item', 'rescue_from', 'whenever', 'x rescue nil'].each do |source|
      it "ignores #{source}" do
        expect(control(source)).not_to be_continuation
      end
    end
  end
end
