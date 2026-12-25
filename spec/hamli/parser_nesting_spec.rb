# frozen_string_literal: true

require 'hamli'

RSpec.describe 'Hamli::Parser' do
  let(:result) do
    Hamli.parse(source)
  end

  context 'with blank lines before a malformed tag' do
    let(:source) do
      "\r\n  \r\n%a.link(\r\n%p= user.name\r\n"
    end

    it 'keeps the whole source and the successfully parsed attributes' do
      expect(result.document.slice).to eq(source)
      expect(result.document.body.first.attributes.map(&:slice)).to eq(['.link'])
      expect(result.errors.map(&:message)).to eq(['invalid attribute list'])
    end

    it 'resumes at the next tag without losing its output expression' do
      expect(result.document.body.map(&:name)).to eq(%w[a p])
      expect(result.document.body.last.body.first.ruby_source).to eq('user.name')
    end
  end

  context 'with an inline output block' do
    let(:source) do
      <<~HAML
        %article
          %section= items.each do |item|
            %p= item
          %aside
        %footer
      HAML
    end

    it 'attaches children to the script inside the tag' do
      expect(result.errors).to be_empty
      output = result.document.body.first.body.first.body.fetch(0)
      expect(output).to be_a(Hamli::OutputNode)
      expect(output.body.map(&:name)).to eq(['p'])
    end

    it 'resumes at each outer level' do
      expect(result.document.body.map(&:name)).to eq(%w[article footer])
      expect(result.document.body.first.body.map(&:name)).to eq(%w[section aside])
    end

    it 'freezes both the tag and script bodies' do
      containers = result.document.each_descendant(type: Hamli::ContainerNode)
      expect(containers.map(&:body)).to all(be_frozen)
    end
  end

  context 'with a skipped indentation level' do
    let(:source) do
      <<~HAML
        %article
          %header
              %invalid
            %orphan
          %aside
        %footer
      HAML
    end

    it 'recovers without attaching later lines to the wrong sibling' do
      expect(result.errors.map { |error| error.location.start_line }).to eq([3, 4])
      expect(result.document.body.map(&:name)).to eq(%w[article footer])
      expect(result.document.body.first.body.map(&:name)).to eq(%w[header aside])
    end
  end
end
