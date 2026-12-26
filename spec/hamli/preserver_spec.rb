# frozen_string_literal: true

require 'hamli'
require_relative '../support/preservation_samples'

RSpec.describe Hamli::Preserver do
  PreservationSamples::CASES.each do |content, preserved|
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
end
