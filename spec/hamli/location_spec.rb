# frozen_string_literal: true

require 'hamli'

RSpec.describe Hamli::Location do
  ["\n", "\r\n", "\r"].each do |newline|
    context "with #{newline.inspect} line endings" do
      let(:document) do
        Hamli.parse("%p 日本#{newline}%p= 名前#{newline}").value
      end

      it 'uses exclusive byte offsets and character columns' do
        span = document.each_descendant(type: Hamli::OutputNode).first.location
        expect([span.start_line, span.start_column]).to eq([2, 4])
        expect([span.end_line, span.end_column]).to eq([2, 6])
        expect(span.length).to eq(6)
        expect(span.slice).to eq('名前')
      end

      it 'places the exclusive end after a final newline on the following line' do
        span = document.location
        expect([span.end_line, span.end_column]).to eq([3, 0])
        expect(span.length).to eq(span.slice.bytesize)
      end
    end
  end

  it 'locates the end of a multiline script in the original source' do
    script = Hamli.parse("= foo,\r\n  名前").value.body.first
    expect(script.ruby_source).to eq('foo, 名前')
    expect([script.location.end_line, script.location.end_column]).to eq([2, 4])
    expect(script.location.length).to eq(script.slice.bytesize)
  end

  it 'recovers on the next line after invalid indentation with bare CR' do
    result = Hamli.parse("%p\r  %a\r %b\r%h2")
    expect(result.errors.first.location.start_line).to eq(3)
    expect(result.value.body.last.slice).to eq('%h2')
  end

  it 'handles empty input' do
    span = Hamli.parse('').value.location
    expect([span.start_line, span.start_column]).to eq([1, 0])
    expect([span.end_line, span.end_column, span.length]).to eq([1, 0, 0])
  end

  it 'reuses the frozen line index across location queries' do
    source = Hamli.parse("a\nb").value.location.source
    starts = source.line_starts
    expect(starts).to be_frozen
    expect(source.line_starts).to equal(starts)
  end

  it 'counts mixed newlines once each' do
    source = Hamli.parse("a\rb\r\nc\nd").value.location.source
    expect(source.line_starts).to eq([0, 2, 5, 7])
  end
end
