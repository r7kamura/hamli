# frozen_string_literal: true

RSpec.describe LegacyHamli::Parser do
  describe '#call' do
    subject do
      instance.call(source)
    end

    let(:instance) do
      described_class.new
    end

    let(:source) do
      raise NotImplementedError
    end

    context 'with tag line' do
      let(:source) do
        <<~HAML
          %div
        HAML
      end

      it 'returns expected S-expression' do
        is_expected.to eq(
          [:multi, [:html, :tag, 'div', %i[html attrs], [:multi, [:newline]]]]
        )
      end
    end

    context 'with tag line text block' do
      let(:source) do
        <<~HAML
          %div a b
        HAML
      end

      it 'returns expected S-expression' do
        is_expected.to eq(
          [:multi, [:html, :tag, 'div', %i[html attrs], [:hamli, :text, [:multi, [:hamli, :interpolate, 5, 8, 'a b']]]], [:newline]]
        )
      end
    end

    context 'with indentation' do
      let(:source) do
        <<~HAML
          %div
            %div
        HAML
      end

      it 'returns expected S-expression' do
        is_expected.to eq(
          [:multi, [:html, :tag, 'div', %i[html attrs], [:multi, [:newline], [:html, :tag, 'div', %i[html attrs], [:multi, [:newline]]]]]]
        )
      end
    end

    context 'with text line' do
      let(:source) do
        <<~HAML
          a
        HAML
      end

      it 'returns expected S-expression' do
        is_expected.to eq(
          [:multi, [:hamli, :text, [:multi, [:hamli, :interpolate, 0, 1, 'a']]], [:newline]]
        )
      end
    end

    context 'with text line starting with interpolation' do
      let(:source) do
        <<~'HAML'
          #{a} b
        HAML
      end

      it 'returns expected S-expression' do
        is_expected.to eq(
          [:multi, [:hamli, :text, [:multi, [:hamli, :interpolate, 0, 6, '#{a} b']]], [:newline]]
        )
      end
    end

    context 'with text line starting with backslash' do
      let(:source) do
        <<~'HAML'
          \#{a}
        HAML
      end

      it 'returns expected S-expression' do
        is_expected.to eq(
          [:multi, [:hamli, :text, [:multi, [:hamli, :interpolate, 1, 5, '#{a}']]], [:newline]]
        )
      end
    end

    context 'with ID shortcut' do
      let(:source) do
        <<~HAML
          #a
        HAML
      end

      it 'returns expected S-expression' do
        is_expected.to eq(
          [:multi, [:html, :tag, 'div', [:html, :attrs, [:html, :attr, 'id', [:static, 'a']]], [:multi, [:newline]]]]
        )
      end
    end

    context 'with class shortcut' do
      let(:source) do
        <<~HAML
          .a
        HAML
      end

      it 'returns expected S-expression' do
        is_expected.to eq(
          [:multi, [:html, :tag, 'div', [:html, :attrs, [:html, :attr, 'class', [:static, 'a']]], [:multi, [:newline]]]]
        )
      end
    end

    context 'with both shortcuts' do
      let(:source) do
        <<~HAML
          .a#b
        HAML
      end

      it 'returns expected S-expression' do
        is_expected.to eq(
          [:multi, [:html, :tag, 'div', [:html, :attrs, [:html, :attr, 'class', [:static, 'a']], [:html, :attr, 'id', [:static, 'b']]], [:multi, [:newline]]]]
        )
      end
    end

    context 'with Ruby attributes' do
      let(:source) do
        <<~HAML
          %div{ :a => b }
        HAML
      end

      it 'returns expected S-expression' do
        is_expected.to eq(
          [:multi, [:html, :tag, 'div', [:html, :attrs, [:hamli, :ruby_attributes, [:hamli, :position, 4, 15, '{ :a => b }']]], [:multi, [:newline]]]]
        )
      end
    end

    context 'with Ruby attributes with nested braces' do
      let(:source) do
        <<~HAML
          %div{ :data => { a => b } }
        HAML
      end

      it 'returns expected S-expression' do
        is_expected.to eq(
          [:multi, [:html, :tag, 'div', [:html, :attrs, [:hamli, :ruby_attributes, [:hamli, :position, 4, 27, '{ :data => { a => b } }']]], [:multi, [:newline]]]]
        )
      end
    end

    context 'with Ruby attributes with line break' do
      let(:source) do
        <<~HAML
          %div{ :a => b,
                :c => d}
        HAML
      end

      it 'returns expected S-expression' do
        is_expected.to eq(
          [:multi, [:html, :tag, 'div', [:html, :attrs, [:hamli, :ruby_attributes, [:hamli, :position, 4, 29, "{ :a => b,\n      :c => d}"]]], [:multi, [:newline]]]]
        )
      end
    end

    context 'with HTML-style attributes with boolean value' do
      let(:source) do
        <<~HAML
          %div(a)
        HAML
      end

      it 'returns expected S-expression' do
        is_expected.to eq(
          [:multi, [:html, :tag, 'div', [:html, :attrs, [:html, :attr, nil, [:static, true]]], [:multi, [:newline]]]]
        )
      end
    end

    context 'with HTML-style attributes with local variable' do
      let(:source) do
        <<~HAML
          %div(a=b)
        HAML
      end

      it 'returns expected S-expression' do
        is_expected.to eq(
          [:multi, [:html, :tag, 'div', [:html, :attrs, [:html, :attr, nil, [:hamli, :position, 7, 8, [:dynamic, 'b']]]], [:multi, [:newline]]]]
        )
      end
    end

    context 'with HTML-style attributes with class variable' do
      let(:source) do
        <<~HAML
          %div(a=@@b)
        HAML
      end

      it 'returns expected S-expression' do
        is_expected.to eq(
          [:multi, [:html, :tag, 'div', [:html, :attrs, [:html, :attr, nil, [:hamli, :position, 7, 10, [:dynamic, '@@b']]]], [:multi, [:newline]]]]
        )
      end
    end

    context 'with HTML-style attributes with instance variable' do
      let(:source) do
        <<~HAML
          %div(a=@b)
        HAML
      end

      it 'returns expected S-expression' do
        is_expected.to eq(
          [:multi, [:html, :tag, 'div', [:html, :attrs, [:html, :attr, nil, [:hamli, :position, 7, 9, [:dynamic, '@b']]]], [:multi, [:newline]]]]
        )
      end
    end

    context 'with HTML-style attributes with global variable' do
      let(:source) do
        <<~HAML
          %div(a=$b)
        HAML
      end

      it 'returns expected S-expression' do
        is_expected.to eq(
          [:multi, [:html, :tag, 'div', [:html, :attrs, [:html, :attr, nil, [:hamli, :position, 7, 9, [:dynamic, '$b']]]], [:multi, [:newline]]]]
        )
      end
    end

    context 'with HTML-style attributes with multi keys' do
      let(:source) do
        <<~HAML
          %div(key1=value1 key2=value2)
        HAML
      end

      it 'returns expected S-expression' do
        is_expected.to eq(
          [:multi, [:html, :tag, 'div', [:html, :attrs, [:html, :attr, nil, [:hamli, :position, 10, 16, [:dynamic, 'value1']]], [:html, :attr, nil, [:hamli, :position, 22, 28, [:dynamic, 'value2']]]], [:multi, [:newline]]]]
        )
      end
    end

    context 'with HTML-style attributes with line break' do
      let(:source) do
        <<~HAML
          %div(key1=value1
               key2=value2)
        HAML
      end

      it 'returns expected S-expression' do
        is_expected.to eq(
          [:multi, [:html, :tag, 'div', [:html, :attrs, [:html, :attr, nil, [:hamli, :position, 10, 16, [:dynamic, 'value1']]], [:html, :attr, nil, [:hamli, :position, 27, 33, [:dynamic, 'value2']]]], [:multi, [:newline]]]]
        )
      end
    end

    context 'with HTML-style attributes with quoted value' do
      let(:source) do
        <<~HAML
          %div(a="b")
        HAML
      end

      it 'returns expected S-expression' do
        is_expected.to eq(
          [:multi, [:html, :tag, 'div', [:html, :attrs, [:html, :attr, nil, [:hamli, :interpolate, 8, 9, 'b']]], [:multi, [:newline]]]]
        )
      end
    end

    ['%a{ b: c', '%a[b', '%a(b', '%a(b="c'].each do |source|
      context "with unclosed attributes `#{source}`" do
        let(:source) { source }

        it 'raises an error' do
          expect { subject }.to raise_error(LegacyHamli::Errors::UnexpectedEosError)
        end
      end
    end

    context 'with invalid HTML-style attributes' do
      let(:source) { '%a(b=)' }

      it 'raises an error' do
        expect { subject }.to raise_error(LegacyHamli::Errors::InvalidAttributeError)
      end
    end

    context 'with HTML-style attributes with symbols in name' do
      let(:source) do
        <<~HAML
          %div(@a.b="}")
        HAML
      end

      it 'returns expected S-expression' do
        is_expected.to eq(
          [:multi, [:html, :tag, 'div', [:html, :attrs, [:html, :attr, nil, [:hamli, :interpolate, 11, 12, '}']]], [:multi, [:newline]]]]
        )
      end
    end

    context 'with object reference' do
      let(:source) do
        <<~HAML
          %div[@user, :greeting]
        HAML
      end

      it 'returns expected S-expression' do
        is_expected.to eq(
          [:multi, [:html, :tag, 'div', [:html, :attrs, [:hamli, :object_reference, [:hamli, :position, 4, 22, '[@user, :greeting]']]], [:multi, [:newline]]]]
        )
      end
    end

    context 'with object reference and Ruby attributes' do
      let(:source) do
        <<~HAML
          %div[user]{:class => 'alpha bravo'}
        HAML
      end

      it 'returns expected S-expression' do
        is_expected.to eq(
          [:multi, [:html, :tag, 'div', [:html, :attrs, [:hamli, :object_reference, [:hamli, :position, 4, 10, '[user]']], [:hamli, :ruby_attributes, [:hamli, :position, 10, 35, "{:class => 'alpha bravo'}"]]], [:multi, [:newline]]]]
        )
      end
    end

    context 'with tag name and output block' do
      let(:source) do
        <<~HAML
          %div= a
        HAML
      end

      it 'returns expected S-expression' do
        is_expected.to eq(
          [:multi, [:html, :tag, 'div', %i[html attrs], [:hamli, :position, 6, 7, [:hamli, :output, false, 'a', [:multi, [:newline]]]]]]
        )
      end
    end

    context 'with whitespace removal markers' do
      let(:source) do
        <<~HAML
          %p<>
            = a
        HAML
      end

      it 'returns expected S-expression' do
        is_expected.to eq(
          [:multi, [:html, :tag, 'p', %i[html attrs], [:multi, [:newline], [:hamli, :position, 9, 10, [:hamli, :output, false, 'a', [:multi, [:newline]]]]]]]
        )
      end
    end

    context 'with slash after space in tag text' do
      let(:source) do
        <<~HAML
          %p /a
        HAML
      end

      it 'returns expected S-expression' do
        is_expected.to eq(
          [:multi, [:html, :tag, 'p', %i[html attrs], [:hamli, :text, [:multi, [:hamli, :interpolate, 3, 5, '/a']]]], [:newline]]
        )
      end
    end

    context 'with malformed indentation' do
      let(:source) { "%p\n    a\n  b\n" }

      it 'raises an error with its position' do
        expect { subject }.to raise_error(an_object_having_attributes(line_number: 3, column: 3))
      end
    end

    context 'with HTML comment' do
      let(:source) do
        <<~HAML
          / a
        HAML
      end

      it 'returns expected S-expression' do
        is_expected.to eq(
          [:multi, [:html, :comment, [:multi, [:hamli, :text, [:multi, [:hamli, :interpolate, 1, 3, ' a']]], [:newline]]]]
        )
      end
    end

    context 'with HTML comment with indent' do
      let(:source) do
        <<~HAML
          /
            %div a
        HAML
      end

      it 'returns expected S-expression' do
        is_expected.to eq(
          [:multi, [:html, :comment, [:multi, [:newline], [:html, :tag, 'div', %i[html attrs], [:hamli, :text, [:multi, [:hamli, :interpolate, 9, 10, 'a']]]], [:newline]]]]
        )
      end
    end

    context 'with HTML conditional comment' do
      let(:source) do
        <<~HAML
          /[if IE]
            %div a
        HAML
      end

      it 'returns expected S-expression' do
        is_expected.to eq(
          [:multi, [:html, :condcomment, '[if IE]', [:multi, [:newline], [:html, :tag, 'div', %i[html attrs], [:hamli, :text, [:multi, [:hamli, :interpolate, 16, 17, 'a']]]], [:newline]]]]
        )
      end
    end

    context 'with filter' do
      let(:source) do
        <<~HAML
          :javascript
            a
        HAML
      end

      it 'returns expected S-expression' do
        is_expected.to eq(
          [:multi, [:hamli, :filter, 'javascript', [:multi, [:newline], [:hamli, :interpolate, 14, 15, 'a']]], [:newline]]
        )
      end
    end

    context 'with multi-line interpolation in filter' do
      let(:source) do
        <<~'HAML'
          :javascript
            #{a(
              b
            )}
        HAML
      end

      it 'returns expected S-expression' do
        is_expected.to eq(
          [:multi, [:hamli, :filter, 'javascript', [:multi, [:newline], [:hamli, :interpolate, 14, 29, "\#{a(\n    b\n  )}"]]], [:newline]]
        )
      end
    end

    context 'with Haml comment' do
      let(:source) do
        <<~HAML
          -# a
        HAML
      end

      it 'returns expected S-expression' do
        is_expected.to eq(
          [:multi, [:hamli, :comment, 2, 4, ' a'], [:newline]]
        )
      end
    end

    context 'with Haml comment with indent' do
      let(:source) do
        <<~HAML
          -#
            a
              b
        HAML
      end

      it 'returns expected S-expression' do
        is_expected.to eq(
          [:multi, [:hamli, :comment, 2, 2, ''], [:newline], [:newline], [:newline]]
        )
      end
    end

    context 'with Haml comment in tag' do
      let(:source) do
        <<~HAML
          %div
            -# a
        HAML
      end

      it 'returns expected S-expression' do
        is_expected.to eq(
          [:multi, [:html, :tag, 'div', %i[html attrs], [:multi, [:newline], [:hamli, :comment, 9, 11, ' a'], [:newline]]]]
        )
      end
    end

    context 'with control line' do
      let(:source) do
        <<~HAML
          - a
        HAML
      end

      it 'returns expected S-expression' do
        is_expected.to eq(
          [:multi, [:hamli, :position, 2, 3, [:hamli, :control, false, 'a', [:multi, [:newline]]]]]
        )
      end
    end

    context 'with control line with pipe multi-line' do
      let(:source) do
        <<~HAML
          - a |
            b |
        HAML
      end

      it 'returns expected S-expression' do
        is_expected.to eq(
          [:multi, [:hamli, :position, 2, 11, [:hamli, :control, false, "a \n  b ", [:multi, [:newline]]]]]
        )
      end
    end

    context 'with pipe multi-line followed by another line' do
      let(:source) do
        <<~HAML
          - a + |
            b |
          = c
        HAML
      end

      it 'returns expected S-expression' do
        is_expected.to eq(
          [:multi, [:hamli, :position, 2, 13, [:hamli, :control, false, "a + \n  b ", [:multi, [:newline]]]],
           [:hamli, :position, 16, 17, [:hamli, :output, false, 'c', [:multi, [:newline]]]]]
        )
      end
    end

    context 'with control line that ends with pipe' do
      let(:source) do
        <<~HAML
          - a do |b|
        HAML
      end

      it 'returns expected S-expression' do
        is_expected.to eq(
          [:multi, [:hamli, :position, 2, 10, [:hamli, :control, false, 'a do |b|', [:multi, [:newline]]]]]
        )
      end
    end

    context 'with output line' do
      let(:source) do
        <<~HAML
          = a
        HAML
      end

      it 'returns expected S-expression' do
        is_expected.to eq(
          [:multi, [:hamli, :position, 2, 3, [:hamli, :output, false, 'a', [:multi, [:newline]]]]]
        )
      end
    end

    context 'with output line with line break' do
      let(:source) do
        <<~HAML
          = a,
              b
        HAML
      end

      it 'returns expected S-expression' do
        is_expected.to eq(
          [:multi, [:hamli, :position, 2, 10, [:hamli, :output, false, "a,\n    b", [:multi, [:newline]]]]]
        )
      end
    end

    context 'with output line with line break and blank line' do
      let(:source) do
        <<~HAML
          = a,

            b
        HAML
      end

      it 'returns expected S-expression' do
        is_expected.to eq(
          [:multi, [:hamli, :position, 2, 9, [:hamli, :output, false, "a,\n\n  b", [:multi, [:newline]]]]]
        )
      end
    end

    context 'with escaped output line' do
      let(:source) do
        <<~HAML
          &= a
        HAML
      end

      it 'returns expected S-expression' do
        is_expected.to eq(
          [:multi, [:hamli, :position, 3, 4, [:hamli, :output, true, 'a', [:multi, [:newline]]]]]
        )
      end
    end

    context 'with non-escaped output line' do
      let(:source) do
        <<~HAML
          != a
        HAML
      end

      it 'returns expected S-expression' do
        is_expected.to eq(
          [:multi, [:hamli, :position, 3, 4, [:hamli, :output, false, 'a', [:multi, [:newline]]]]]
        )
      end
    end

    context 'with whitespace-preserving output line' do
      let(:source) do
        <<~HAML
          ~ a
        HAML
      end

      it 'returns expected S-expression' do
        is_expected.to eq(
          [:multi, [:hamli, :position, 2, 3, [:hamli, :output, false, 'a', [:multi, [:newline]]]]]
        )
      end
    end

    context 'with interpolated text line' do
      let(:source) do
        <<~HAML
          == a
        HAML
      end

      it 'returns expected S-expression' do
        is_expected.to eq(
          [:multi, [:hamli, :text, [:multi, [:hamli, :interpolate, 3, 4, 'a']]], [:newline]]
        )
      end
    end

    context 'with tag name and escaped output' do
      let(:source) do
        <<~HAML
          %p&= a
        HAML
      end

      it 'returns expected S-expression' do
        is_expected.to eq(
          [:multi, [:html, :tag, 'p', %i[html attrs], [:hamli, :position, 5, 6, [:hamli, :output, true, 'a', [:multi, [:newline]]]]]]
        )
      end
    end

    context 'with tag name and non-escaped output' do
      let(:source) do
        <<~HAML
          %p!= a
        HAML
      end

      it 'returns expected S-expression' do
        is_expected.to eq(
          [:multi, [:html, :tag, 'p', %i[html attrs], [:hamli, :position, 5, 6, [:hamli, :output, false, 'a', [:multi, [:newline]]]]]]
        )
      end
    end

    context 'with tag name and interpolated text' do
      let(:source) do
        <<~HAML
          %p== a
        HAML
      end

      it 'returns expected S-expression' do
        is_expected.to eq(
          [:multi, [:html, :tag, 'p', %i[html attrs], [:hamli, :text, [:multi, [:hamli, :interpolate, 5, 6, 'a']]]], [:newline]]
        )
      end
    end

    context 'with equals sign after space in tag text' do
      let(:source) do
        <<~HAML
          %p = a
        HAML
      end

      it 'returns expected S-expression' do
        is_expected.to eq(
          [:multi, [:html, :tag, 'p', %i[html attrs], [:hamli, :text, [:multi, [:hamli, :interpolate, 3, 6, '= a']]]], [:newline]]
        )
      end
    end

    context 'when using a block variable' do
      let(:source) do
        <<~HAML
          - a do |b|
            .row
              .cell
            .row
              .cell
        HAML
      end

      it 'returns expected S-expression' do
        row = [:html, :tag, 'div', [:html, :attrs, [:html, :attr, 'class', [:static, 'row']]], [:multi, [:newline], [:html, :tag, 'div', [:html, :attrs, [:html, :attr, 'class', [:static, 'cell']]], [:multi, [:newline]]]]]
        multi = [:multi, [:hamli, :position, 2, 10, [:hamli, :control, false, 'a do |b|', [:multi, [:newline], row, row]]]]

        is_expected.to eq(multi)
      end
    end
  end
end
