# frozen_string_literal: true

require 'hamli'

RSpec.describe Hamli::TagNode do
  let(:document) do
    Hamli.parse("%article\n  .body").document
  end

  it 'distinguishes explicit and implicit names' do
    article, body = document.each_descendant(type: described_class).to_a
    expect(article.operator_location.slice).to eq('%')
    expect(article.name_location.slice).to eq('article')
    expect(body.name_location).to be_nil
    expect(body.operator_location).to be_nil
  end
end
