# frozen_string_literal: true

require 'haml'
require 'hamli/experimental'
require_relative '../support/parser_samples'
require_relative '../support/expression_ranges'

RSpec.describe Hamli::Parser do
  {
    'post list' => ParserSamples::ASCII,
    'post list with multibyte text' => ParserSamples::JAPANESE,
    'consecutive lists' => ParserSamples::JAPANESE * 2,
    'conditional branches' => "- if user\n  = user.name\n- else\n  = guest_name\n",
    'nested blocks' => "- groups.each do |group|\n  - group.users.each do |user|\n    %p= user.name\n"
  }.each do |name, source|
    it "extracts the same Ruby as Haml for #{name}" do
      expected = ExpressionRanges.haml(Haml::Parser.new({}).call(source))
      result = Hamli.parse(source)
      expect(result.errors).to be_empty
      expect(ExpressionRanges.prototype(result.value)).to eq(expected)
      expect(ExpressionRanges.hamli(described_class.new.call(source), source)).to eq(expected)
    end
  end
end
