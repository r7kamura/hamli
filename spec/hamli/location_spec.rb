# frozen_string_literal: true

require 'hamli'

RSpec.describe Hamli::Location do
  ["\n", "\r\n", "\r"].each do |newline|
    context "with #{newline.inspect} line endings" do
      let(:document) do
        Hamli.parse("%p 日本#{newline}%p= 名前#{newline}").document
      end

      it 'uses exclusive byte offsets and character columns' do
        span = document.each_descendant(type: Hamli::OutputNode).first.location
        expect([span.start_line, span.start_character_column]).to eq([2, 4])
        expect([span.end_line, span.end_character_column]).to eq([2, 6])
        expect(span.byte_length).to eq(6)
        expect(span.slice).to eq('名前')
      end

      context 'with multibyte characters on both lines' do
        let(:text) do
          "あ#{newline}日🍣本"
        end

        let(:span) do
          described_class.new(Hamli::Source.new(text), text.byteindex('🍣'), text.byteindex('本'))
        end

        it 'counts offsets from the start of the source' do
          expect(span.start_byte_offset).to eq(text.byteindex('🍣'))
          expect(span.end_byte_offset).to eq(text.byteindex('本'))
          expect(span.start_character_offset).to eq(text.index('🍣'))
          expect(span.end_character_offset).to eq(text.index('本'))
          expect(text[span.start_character_offset...span.end_character_offset]).to eq(span.slice)
        end

        it 'counts columns from the start of the line' do
          expect([span.start_byte_column, span.end_byte_column]).to eq([3, 7])
          expect([span.start_character_column, span.end_character_column]).to eq([1, 2])
          expect([span.byte_length, span.character_length]).to eq([4, 1])
        end
      end

      it 'places the exclusive end after a final newline on the following line' do
        span = document.location
        expect([span.end_line, span.end_character_column]).to eq([3, 0])
        expect(span.byte_length).to eq(span.slice.bytesize)
      end
    end
  end

  it 'locates the end of a multiline script in the original source' do
    script = Hamli.parse("= foo,\r\n  名前").document.body.first
    expect(script.ruby_source).to eq('foo, 名前')
    expect([script.location.end_line, script.location.end_character_column]).to eq([2, 4])
    expect(script.location.byte_length).to eq(script.slice.bytesize)
  end

  it 'recovers on the next line after invalid indentation with bare CR' do
    result = Hamli.parse("%p\r  %a\r %b\r%h2")
    expect(result.errors.first.location.start_line).to eq(3)
    expect(result.document.body.last.slice).to eq('%h2')
  end

  it 'handles empty input' do
    span = Hamli.parse('').document.location
    expect([span.start_line, span.start_character_column]).to eq([1, 0])
    expect([span.end_line, span.end_character_column, span.byte_length]).to eq([1, 0, 0])
  end

  it 'reuses the frozen line index across location queries' do
    source = Hamli.parse("a\nb").document.location.source
    starts = source.line_starts
    expect(starts).to be_frozen
    expect(source.line_starts).to equal(starts)
  end

  it 'counts mixed newlines once each' do
    source = Hamli.parse("a\rb\r\nc\nd").document.location.source
    expect(source.line_starts).to eq([0, 2, 5, 7])
  end
end
