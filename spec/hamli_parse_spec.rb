# frozen_string_literal: true

require 'hamli'
require_relative 'support/parser_samples'
require_relative 'support/tree_dump'

RSpec.describe Hamli, '.parse' do
  include TreeDump

  let(:errors) do
    []
  end

  let(:interpolations) do
    described_class.parse(haml).document.each_descendant(type: Hamli::InterpolationNode).to_a
  end

  let(:result) do
    described_class.parse(haml)
  end

  shared_examples 'a parsed Haml document' do
    it 'matches the expected tree and diagnostics' do
      result = described_class.parse(haml)
      expect(result.errors.map(&:message)).to eq(errors)
      expect(dump_tree(result.document)).to eq(tree)
    end
  end

  shared_examples 'an invalid Haml document' do
    it 'reports the expected errors' do
      expect(described_class.parse(haml).errors.map(&:message)).to eq(errors)
    end
  end

  shared_examples 'interpolated text' do
    it 'locates each expression' do
      expect(interpolations.map(&:slice)).to eq(slices)
      expect(interpolations.map { |node| node.content_location.slice }).to eq(slices.map { |slice| slice.delete_prefix('#').delete_prefix('{').delete_suffix('}') })
    end
  end

  def encode_template(encoding, template = "%p a\n")
    template.encode(encoding)
  rescue Encoding::ConverterNotFoundError
    template.b.force_encoding(encoding)
  end

  def invalid_utf16le
    ("%p \n".encode('UTF-16LE').b + "\x00\xD8".b + "\n\x00".b).force_encoding('UTF-16LE')
  end

  context 'with empty input' do
    let(:haml) do
      ''
    end

    let(:tree) do
      <<~TREE
        Document
      TREE
    end

    it_behaves_like 'a parsed Haml document'

    it 'returns an empty document for empty input' do
      expect(described_class.parse(haml).document.children).to be_empty
    end
  end

  context 'with Japanese text and CRLF line endings' do
    let(:haml) do
      ParserSamples::JAPANESE.gsub("\n", "\r\n")
    end

    let(:tree) do
      <<~TREE
        Document
          Tag "h2"
            Text "投稿一覧"
          Control "- @posts.each do |post|"
            Tag "article"
              Class ".post"
              Tag "h3"
                Output "= post.title"
              Tag "p"
                Output "= post.body"
              Output "= link_to post.author, post"
      TREE
    end

    let(:result) do
      described_class.parse(haml)
    end

    let(:article) do
      result.document.children.last.children.first
    end

    it_behaves_like 'a parsed Haml document'

    it 'retains nested tags and class shortcuts' do
      expect(result.errors).to be_empty
      expect(result.document.children.first.body.first.location.slice).to eq('投稿一覧')
      expect(article.name).to eq('article')
      expect(article.attributes.first.location.slice).to eq('.post')
    end

    it 'retains byte offsets across CRLF lines' do
      span = article.body.first.children.first.location
      expect(span.slice).to eq('post.title')
      expect(span.start_byte_offset).to eq(haml.byteindex('post.title'))
      expect(span.start_line).to eq(4)
      expect(span.start_character_column).to eq(9)
    end
  end

  context 'with multibyte text before a script' do
    let(:haml) do
      <<~HAML
        %p.abc= 名前
      HAML
    end

    let(:tree) do
      <<~TREE
        Document
          Tag "p"
            Class ".abc"
            Output "= 名前"
      TREE
    end

    it_behaves_like 'a parsed Haml document'

    it 'counts characters for columns and bytes for offsets' do
      location = described_class.parse(haml).document.children.first.body.first.location
      expect(location.slice).to eq('名前')
      expect(location.end_byte_offset - location.start_byte_offset).to eq(6)
      expect(Hamli::Location.new(location.source, 11, 14).start_character_column).to eq(9)
    end
  end

  context 'with a self-closing and an ordinary tag' do
    let(:haml) do
      "%hr.spacer/  \n%hr"
    end

    let(:tree) do
      <<~TREE
        Document
          Tag "hr"
            Class ".spacer"
          Tag "hr"
      TREE
    end

    it_behaves_like 'a parsed Haml document'

    it 'distinguishes explicit self-closing tags and records the slash separately' do
      explicit, implicit = described_class.parse(haml).document.body
      expect(explicit.slice).to eq('%hr.spacer/')
      expect(explicit.self_closing_location.slice).to eq('/')
      expect(explicit).to be_self_closing
      expect(implicit).not_to be_self_closing
    end
  end

  context 'with content after a self-closing tag' do
    let(:haml) do
      <<~HAML.chomp
        %br/ text
        %hr/
          %p
        %footer
      HAML
    end

    let(:tree) do
      <<~TREE
        Document
          Tag "br"
          Tag "hr"
          Tag "footer"
      TREE
    end

    let(:errors) do
      ['self-closing tag cannot have content', 'unexpected indentation']
    end

    it_behaves_like 'a parsed Haml document'

    it 'rejects content on self-closing tags and resumes at the next sibling' do
      result = described_class.parse(haml)
      expect(result.errors.map { |error| error.location.slice.strip }).to eq(['text', '%p'])
      expect(result.document.body.map(&:name)).to eq(%w[br hr footer])
    end
  end

  context 'with explicit whitespace controls' do
    let(:haml) do
      <<~HAML.chomp
        %pre
        %p<
        %p>
        %p<>
      HAML
    end

    let(:tree) do
      <<~TREE
        Document
          Tag "pre"
          Tag "p"
          Tag "p"
          Tag "p"
      TREE
    end

    it_behaves_like 'a parsed Haml document'

    it 'reports only explicit whitespace controls' do
      nodes = described_class.parse(haml).document.body

      expect(nodes.map(&:inner_whitespace_control?)).to eq([false, true, false, true])
      expect(nodes.map(&:outer_whitespace_control?)).to eq([false, false, true, true])
    end
  end

  context 'with a missing ID in "#"' do
    let(:haml) do
      "日本語\r\n#"
    end

    let(:tree) do
      <<~TREE
        Document
          Text "日本語"
      TREE
    end

    let(:errors) do
      ['expected ID after #']
    end

    it_behaves_like 'a parsed Haml document'

    it 'locates the missing ID in "#"' do
      error = described_class.parse(haml).errors.first

      expect(error.message).to eq('expected ID after #')
      expect(error.location).to have_attributes(slice: '#', start_line: 2, start_character_column: 0)
    end
  end

  context 'with a missing ID in "#!"' do
    let(:haml) do
      "日本語\r\n#!"
    end

    let(:tree) do
      <<~TREE
        Document
          Text "日本語"
      TREE
    end

    let(:errors) do
      ['expected ID after #']
    end

    it_behaves_like 'a parsed Haml document'

    it 'locates the missing ID in "#!"' do
      error = described_class.parse(haml).errors.first

      expect(error.message).to eq('expected ID after #')
      expect(error.location).to have_attributes(slice: '#', start_line: 2, start_character_column: 0)
    end
  end

  context 'with a missing ID in "#?"' do
    let(:haml) do
      "日本語\r\n#?"
    end

    let(:tree) do
      <<~TREE
        Document
          Text "日本語"
      TREE
    end

    let(:errors) do
      ['expected ID after #']
    end

    it_behaves_like 'a parsed Haml document'

    it 'locates the missing ID in "#?"' do
      error = described_class.parse(haml).errors.first

      expect(error.message).to eq('expected ID after #')
      expect(error.location).to have_attributes(slice: '#', start_line: 2, start_character_column: 0)
    end
  end

  context 'with a missing ID in "#あ"' do
    let(:haml) do
      "日本語\r\n#あ"
    end

    let(:tree) do
      <<~TREE
        Document
          Text "日本語"
      TREE
    end

    let(:errors) do
      ['expected ID after #']
    end

    it_behaves_like 'a parsed Haml document'

    it 'locates the missing ID in "#あ"' do
      error = described_class.parse(haml).errors.first

      expect(error.message).to eq('expected ID after #')
      expect(error.location).to have_attributes(slice: '#', start_line: 2, start_character_column: 0)
    end
  end

  context 'with a missing ID in "# x"' do
    let(:haml) do
      "日本語\r\n# x"
    end

    let(:tree) do
      <<~TREE
        Document
          Text "日本語"
      TREE
    end

    let(:errors) do
      ['expected ID after #']
    end

    it_behaves_like 'a parsed Haml document'

    it 'locates the missing ID in "# x"' do
      error = described_class.parse(haml).errors.first

      expect(error.message).to eq('expected ID after #')
      expect(error.location).to have_attributes(slice: '#', start_line: 2, start_character_column: 0)
    end
  end

  context 'with "#1"' do
    let(:haml) do
      '#1'
    end

    it 'accepts "#1"' do
      expect(described_class.parse(haml).errors).to be_empty
    end
  end

  context 'with "#a-b"' do
    let(:haml) do
      '#a-b'
    end

    it 'accepts "#a-b"' do
      expect(described_class.parse(haml).errors).to be_empty
    end
  end

  context 'with "#:x"' do
    let(:haml) do
      '#:x'
    end

    it 'accepts "#:x"' do
      expect(described_class.parse(haml).errors).to be_empty
    end
  end

  context 'with "#{1}"' do
    let(:haml) do
      "\#{1}"
    end

    it 'accepts "#{1}"' do
      expect(described_class.parse(haml).errors).to be_empty
    end
  end

  context 'with "#@foo"' do
    let(:haml) do
      "\#@foo"
    end

    it 'accepts "#@foo"' do
      expect(described_class.parse(haml).errors).to be_empty
    end
  end

  context 'with "#$0"' do
    let(:haml) do
      "\#$0"
    end

    it 'accepts "#$0"' do
      expect(described_class.parse(haml).errors).to be_empty
    end
  end

  context 'with "\\\\#"' do
    let(:haml) do
      '\\#'
    end

    it 'accepts "\\\\#"' do
      expect(described_class.parse(haml).errors).to be_empty
    end
  end

  context 'with "%p #"' do
    let(:haml) do
      '%p #'
    end

    it 'accepts "%p #"' do
      expect(described_class.parse(haml).errors).to be_empty
    end
  end

  context 'with whitespace control before output' do
    let(:haml) do
      <<~HAML.chomp
        %span{ title: title }><= name
      HAML
    end

    let(:tree) do
      <<~TREE
        Document
          Tag "span"
            HashAttributes "{ title: title }"
            Output "= name"
      TREE
    end

    it_behaves_like 'a parsed Haml document'

    it 'retains whitespace control between attributes and the output marker' do
      tag = described_class.parse(haml).document.body.first
      expect(tag.whitespace_control_location.slice).to eq('><')
      expect(tag.body.first.slice).to eq('name')
    end
  end

  context 'with interpolation after an ID marker' do
    let(:haml) do
      <<~'HAML'.chomp
        %p#{x}
      HAML
    end

    let(:tree) do
      <<~TREE
        Document
          Tag "p"
      TREE
    end

    let(:errors) do
      ['unsupported syntax']
    end

    it_behaves_like 'a parsed Haml document'

    it 'rejects interpolation in place of an id' do
      result = described_class.parse(haml)
      expect(result.errors.map(&:message)).to eq(['unsupported syntax'])
      expect(result.errors.first.location.slice).to eq('#{x}')
    end
  end

  context 'with %p(a="1")#b' do
    let(:haml) do
      '%p(a="1")#b'
    end

    it 'starts the text immediately after the tag' do
      tag = described_class.parse(haml).document.body.first
      expect(tag.slice).to eq('%p(a="1")')
      expect(tag.body.first).to be_a(Hamli::TextNode)
      expect(tag.body.first.location.start_byte_offset).to eq('%p(a="1")'.bytesize)
      expect(tag.body.first.slice).to eq('#b')
    end
  end

  context 'with %p(a="1")(b="1")' do
    let(:haml) do
      '%p(a="1")(b="1")'
    end

    it 'starts the text immediately after the tag' do
      tag = described_class.parse(haml).document.body.first
      expect(tag.slice).to eq('%p(a="1")')
      expect(tag.body.first).to be_a(Hamli::TextNode)
      expect(tag.body.first.location.start_byte_offset).to eq('%p(a="1")'.bytesize)
      expect(tag.body.first.slice).to eq('(b="1")')
    end
  end

  context 'with %p(a="1").b' do
    let(:haml) do
      '%p(a="1").b'
    end

    it 'starts the text immediately after the tag' do
      tag = described_class.parse(haml).document.body.first
      expect(tag.slice).to eq('%p(a="1")')
      expect(tag.body.first).to be_a(Hamli::TextNode)
      expect(tag.body.first.location.start_byte_offset).to eq('%p(a="1")'.bytesize)
      expect(tag.body.first.slice).to eq('.b')
    end
  end

  context 'with %p<#b' do
    let(:haml) do
      '%p<#b'
    end

    it 'starts the text immediately after the tag' do
      tag = described_class.parse(haml).document.body.first
      expect(tag.slice).to eq('%p<')
      expect(tag.body.first).to be_a(Hamli::TextNode)
      expect(tag.body.first.location.start_byte_offset).to eq('%p<'.bytesize)
      expect(tag.body.first.slice).to eq('#b')
    end
  end

  context 'with %p<(b="1")' do
    let(:haml) do
      '%p<(b="1")'
    end

    it 'starts the text immediately after the tag' do
      tag = described_class.parse(haml).document.body.first
      expect(tag.slice).to eq('%p<')
      expect(tag.body.first).to be_a(Hamli::TextNode)
      expect(tag.body.first.location.start_byte_offset).to eq('%p<'.bytesize)
      expect(tag.body.first.slice).to eq('(b="1")')
    end
  end

  context 'with %p<.b' do
    let(:haml) do
      '%p<.b'
    end

    it 'starts the text immediately after the tag' do
      tag = described_class.parse(haml).document.body.first
      expect(tag.slice).to eq('%p<')
      expect(tag.body.first).to be_a(Hamli::TextNode)
      expect(tag.body.first.location.start_byte_offset).to eq('%p<'.bytesize)
      expect(tag.body.first.slice).to eq('.b')
    end
  end

  context 'with %p<{b: 1}' do
    let(:haml) do
      '%p<{b: 1}'
    end

    it 'starts the text immediately after the tag' do
      tag = described_class.parse(haml).document.body.first
      expect(tag.slice).to eq('%p<')
      expect(tag.body.first).to be_a(Hamli::TextNode)
      expect(tag.body.first.location.start_byte_offset).to eq('%p<'.bytesize)
      expect(tag.body.first.slice).to eq('{b: 1}')
    end
  end

  context 'with %p>#b' do
    let(:haml) do
      '%p>#b'
    end

    it 'starts the text immediately after the tag' do
      tag = described_class.parse(haml).document.body.first
      expect(tag.slice).to eq('%p>')
      expect(tag.body.first).to be_a(Hamli::TextNode)
      expect(tag.body.first.location.start_byte_offset).to eq('%p>'.bytesize)
      expect(tag.body.first.slice).to eq('#b')
    end
  end

  context 'with %p>(b="1")' do
    let(:haml) do
      '%p>(b="1")'
    end

    it 'starts the text immediately after the tag' do
      tag = described_class.parse(haml).document.body.first
      expect(tag.slice).to eq('%p>')
      expect(tag.body.first).to be_a(Hamli::TextNode)
      expect(tag.body.first.location.start_byte_offset).to eq('%p>'.bytesize)
      expect(tag.body.first.slice).to eq('(b="1")')
    end
  end

  context 'with %p>.b' do
    let(:haml) do
      '%p>.b'
    end

    it 'starts the text immediately after the tag' do
      tag = described_class.parse(haml).document.body.first
      expect(tag.slice).to eq('%p>')
      expect(tag.body.first).to be_a(Hamli::TextNode)
      expect(tag.body.first.location.start_byte_offset).to eq('%p>'.bytesize)
      expect(tag.body.first.slice).to eq('.b')
    end
  end

  context 'with %p>{b: 1}' do
    let(:haml) do
      '%p>{b: 1}'
    end

    it 'starts the text immediately after the tag' do
      tag = described_class.parse(haml).document.body.first
      expect(tag.slice).to eq('%p>')
      expect(tag.body.first).to be_a(Hamli::TextNode)
      expect(tag.body.first.location.start_byte_offset).to eq('%p>'.bytesize)
      expect(tag.body.first.slice).to eq('{b: 1}')
    end
  end

  context 'with %p[nil]#b' do
    let(:haml) do
      '%p[nil]#b'
    end

    it 'starts the text immediately after the tag' do
      tag = described_class.parse(haml).document.body.first
      expect(tag.slice).to eq('%p[nil]')
      expect(tag.body.first).to be_a(Hamli::TextNode)
      expect(tag.body.first.location.start_byte_offset).to eq('%p[nil]'.bytesize)
      expect(tag.body.first.slice).to eq('#b')
    end
  end

  context 'with %p[nil].b' do
    let(:haml) do
      '%p[nil].b'
    end

    it 'starts the text immediately after the tag' do
      tag = described_class.parse(haml).document.body.first
      expect(tag.slice).to eq('%p[nil]')
      expect(tag.body.first).to be_a(Hamli::TextNode)
      expect(tag.body.first.location.start_byte_offset).to eq('%p[nil]'.bytesize)
      expect(tag.body.first.slice).to eq('.b')
    end
  end

  context 'with %p{a: 1}#b' do
    let(:haml) do
      '%p{a: 1}#b'
    end

    it 'starts the text immediately after the tag' do
      tag = described_class.parse(haml).document.body.first
      expect(tag.slice).to eq('%p{a: 1}')
      expect(tag.body.first).to be_a(Hamli::TextNode)
      expect(tag.body.first.location.start_byte_offset).to eq('%p{a: 1}'.bytesize)
      expect(tag.body.first.slice).to eq('#b')
    end
  end

  context 'with %p{a: 1}.b' do
    let(:haml) do
      '%p{a: 1}.b'
    end

    it 'starts the text immediately after the tag' do
      tag = described_class.parse(haml).document.body.first
      expect(tag.slice).to eq('%p{a: 1}')
      expect(tag.body.first).to be_a(Hamli::TextNode)
      expect(tag.body.first.location.start_byte_offset).to eq('%p{a: 1}'.bytesize)
      expect(tag.body.first.slice).to eq('.b')
    end
  end

  context 'with %p{a: 1}{b: 1}' do
    let(:haml) do
      '%p{a: 1}{b: 1}'
    end

    it 'starts the text immediately after the tag' do
      tag = described_class.parse(haml).document.body.first
      expect(tag.slice).to eq('%p{a: 1}')
      expect(tag.body.first).to be_a(Hamli::TextNode)
      expect(tag.body.first.location.start_byte_offset).to eq('%p{a: 1}'.bytesize)
      expect(tag.body.first.slice).to eq('{b: 1}')
    end
  end

  context 'with a div' do
    let(:haml) do
      <<~HAML
        %div
      HAML
    end

    let(:tree) do
      <<~TREE
        Document
          Tag "div"
      TREE
    end

    it_behaves_like 'a parsed Haml document'
  end

  context 'with inline text' do
    let(:haml) do
      <<~HAML
        %div a b
      HAML
    end

    let(:tree) do
      <<~TREE
        Document
          Tag "div"
            Text "a b"
      TREE
    end

    it_behaves_like 'a parsed Haml document'
  end

  context 'with nested divs' do
    let(:haml) do
      <<~HAML
        %div
          %div
      HAML
    end

    let(:tree) do
      <<~TREE
        Document
          Tag "div"
            Tag "div"
      TREE
    end

    it_behaves_like 'a parsed Haml document'
  end

  context 'with a slash in inline text' do
    let(:haml) do
      <<~HAML
        %p /a
      HAML
    end

    let(:tree) do
      <<~TREE
        Document
          Tag "p"
            Text "/a"
      TREE
    end

    it_behaves_like 'a parsed Haml document'
  end

  context 'with inline Ruby output' do
    let(:haml) do
      <<~HAML
        %div= a
      HAML
    end

    let(:tree) do
      <<~TREE
        Document
          Tag "div"
            Output "= a"
      TREE
    end

    it_behaves_like 'a parsed Haml document'
  end

  context 'with whitespace control and nested output' do
    let(:haml) do
      <<~HAML
        %p<>
          = a
      HAML
    end

    let(:tree) do
      <<~TREE
        Document
          Tag "p"
            Output "= a"
      TREE
    end

    it_behaves_like 'a parsed Haml document'
  end

  context 'with escaped inline output' do
    let(:haml) do
      <<~HAML
        %p&= a
      HAML
    end

    let(:tree) do
      <<~TREE
        Document
          Tag "p"
            Output "&= a"
      TREE
    end

    it_behaves_like 'a parsed Haml document'
  end

  context 'with unescaped inline output' do
    let(:haml) do
      <<~HAML
        %p!= a
      HAML
    end

    let(:tree) do
      <<~TREE
        Document
          Tag "p"
            Output "!= a"
      TREE
    end

    it_behaves_like 'a parsed Haml document'
  end

  context 'with a nested Haml comment' do
    let(:haml) do
      <<~HAML
        %div
          -# a
      HAML
    end

    let(:tree) do
      <<~TREE
        Document
          Tag "div"
            HamlComment "-# a"
      TREE
    end

    it_behaves_like 'a parsed Haml document'
  end

  context 'with inline interpolated text' do
    let(:haml) do
      <<~HAML
        %p== a
      HAML
    end

    let(:tree) do
      <<~TREE
        Document
          Tag "p"
            Text "a"
      TREE
    end

    it_behaves_like 'a parsed Haml document'
  end

  context 'with a space before the equals sign' do
    let(:haml) do
      <<~HAML
        %p = a
      HAML
    end

    let(:tree) do
      <<~TREE
        Document
          Tag "p"
            Text "= a"
      TREE
    end

    it_behaves_like 'a parsed Haml document'
  end

  context 'with a nested object reference' do
    let(:haml) do
      <<~HAML.chomp
        %p[items[0]]{data: {a: "}"}} 日本語
      HAML
    end

    let(:tree) do
      <<~'TREE'
        Document
          Tag "p"
            ObjectReference "[items[0]]"
            HashAttributes "{data: {a: \"}\"}}"
            Text "日本語"
      TREE
    end

    it_behaves_like 'a parsed Haml document'

    it 'keeps nested object references and attribute hashes separate' do
      result = described_class.parse(haml)
      expect(result.errors).to be_empty
      expect(result.document.each_descendant(type: Hamli::ObjectReferenceNode).map(&:slice)).to eq(['[items[0]]'])
      expect(result.document.each_descendant(type: Hamli::HashAttributesNode).map(&:slice)).to eq(['{data: {a: "}"}}'])
    end
  end

  context 'with malformed attributes in "%a{ b: c"' do
    let(:haml) do
      '%a{ b: c'
    end

    it 'reports malformed attributes in "%a{ b: c"' do
      expect(described_class.parse(haml)).not_to be_success
    end
  end

  context 'with malformed attributes in "%a[b"' do
    let(:haml) do
      '%a[b'
    end

    it 'reports malformed attributes in "%a[b"' do
      expect(described_class.parse(haml)).not_to be_success
    end
  end

  context 'with malformed attributes in "%a(b"' do
    let(:haml) do
      '%a(b'
    end

    it 'reports malformed attributes in "%a(b"' do
      expect(described_class.parse(haml)).not_to be_success
    end
  end

  context 'with malformed attributes in "%a(b=\\"c"' do
    let(:haml) do
      '%a(b="c'
    end

    it 'reports malformed attributes in "%a(b=\\"c"' do
      expect(described_class.parse(haml)).not_to be_success
    end
  end

  context 'with malformed attributes in "%a(b=)"' do
    let(:haml) do
      '%a(b=)'
    end

    it 'reports malformed attributes in "%a(b=)"' do
      expect(described_class.parse(haml)).not_to be_success
    end
  end

  context 'with an open parenthesis in "%p("' do
    let(:haml) do
      "日本語\r\n%p("
    end

    it 'points to the opening parenthesis in "%p("' do
      error = described_class.parse(haml).errors.first

      expect(error.message).to eq('unclosed attribute list')
      expect(error.location).to have_attributes(slice: '(', start_line: 2, start_character_column: 2)
    end
  end

  context 'with an open parenthesis in "%p(\\n"' do
    let(:haml) do
      "日本語\r\n%p(\n"
    end

    it 'points to the opening parenthesis in "%p(\\n"' do
      error = described_class.parse(haml).errors.first

      expect(error.message).to eq('unclosed attribute list')
      expect(error.location).to have_attributes(slice: '(', start_line: 2, start_character_column: 2)
    end
  end

  context 'with an open parenthesis in "%p(title=\'日本語\'\\r\\n disabled\\r\\n"' do
    let(:haml) do
      "日本語\r\n%p(title='日本語'\r\n  disabled\r\n"
    end

    it 'points to the opening parenthesis in "%p(title=\'日本語\'\\r\\n disabled\\r\\n"' do
      error = described_class.parse(haml).errors.first

      expect(error.message).to eq('unclosed attribute list')
      expect(error.location).to have_attributes(slice: '(', start_line: 2, start_character_column: 2)
    end
  end

  context 'with incomplete attributes' do
    let(:haml) do
      <<~HAML.chomp
        %p(title=
        = name
      HAML
    end

    let(:tree) do
      <<~TREE
        Document
          Tag "p"
          Output "= name"
      TREE
    end

    let(:errors) do
      ['invalid attribute list']
    end

    it_behaves_like 'a parsed Haml document'

    it 'reports incomplete attributes and continues on the following line' do
      partial = described_class.parse(haml)
      expect(partial).not_to be_success
      expect(partial.errors.first.location.start_line).to eq(1)
      expect(partial.document.children.last.location.slice).to eq('name')
    end
  end

  context 'with a partial tag' do
    let(:haml) do
      <<~HAML.chomp
        %article.post
          %h2= post.title
          %p{
          %footer
            = post.author
      HAML
    end

    let(:tree) do
      <<~TREE
        Document
          Tag "article"
            Class ".post"
            Tag "h2"
              Output "= post.title"
            Tag "p"
            Tag "footer"
              Output "= post.author"
      TREE
    end

    let(:errors) do
      ['unclosed attribute hash']
    end

    it_behaves_like 'a parsed Haml document'

    it 'keeps a partial tag and resumes at its sibling' do
      result = described_class.parse(haml)
      expect(result.errors.map { |error| error.location.slice }).to eq(['{'])
      tags = result.document.body.first.body
      expect(tags.map(&:name)).to eq(%w[h2 p footer])
      expect(tags.last.body.first.slice).to eq('post.author')
    end
  end

  context 'with a closing parenthesis in a quoted attribute' do
    let(:haml) do
      <<~'HAML'.chomp
        %p(title="a) #{fn("x")}" disabled)= value
      HAML
    end

    let(:tree) do
      <<~'TREE'
        Document
          Tag "p"
            HtmlAttributes "(title=\"a) \#{fn(\"x\")}\" disabled)"
              HtmlAttribute "title"
                InterpolatedString "\"a) \#{fn(\"x\")}\""
                  Interpolation "\#{fn(\"x\")}"
              HtmlAttribute "disabled"
            Output "= value"
      TREE
    end

    it_behaves_like 'a parsed Haml document'

    it 'retains the full HTML attribute group without losing Ruby after it' do
      tag = described_class.parse(haml).document.body.first
      expect(tag.attributes.first).to be_a(Hamli::HtmlAttributesNode)
      expect(tag.attributes.first.content_location.slice).to eq('title="a) #{fn("x")}" disabled')
      expect(tag.body.first.slice).to eq('value')
    end
  end

  context 'with attributes (disabled){ title: title }' do
    let(:haml) do
      '%p.notice(disabled){ title: title }>=title'
    end

    it 'keeps mixed attributes in source order for (disabled){ title: title }' do
      result = described_class.parse(haml)
      tag = result.document.body.first
      expect(tag.attributes.map(&:slice)).to eq(['.notice', '(disabled)', '{ title: title }'])
      expect(tag.whitespace_control_location.slice).to eq('>')
    end
  end

  context 'with attributes { title: title }(disabled)' do
    let(:haml) do
      '%p.notice{ title: title }(disabled)>=title'
    end

    it 'keeps mixed attributes in source order for { title: title }(disabled)' do
      result = described_class.parse(haml)
      tag = result.document.body.first
      expect(tag.attributes.map(&:slice)).to eq(['.notice', '{ title: title }', '(disabled)'])
      expect(tag.whitespace_control_location.slice).to eq('>')
    end
  end

  context 'with an incomplete second attribute group' do
    let(:haml) do
      <<~HAML.chomp
        %p(disabled){ title: title
        %h2=title
      HAML
    end

    let(:tree) do
      <<~TREE
        Document
          Tag "p"
            HtmlAttributes "(disabled)"
              HtmlAttribute "disabled"
          Tag "h2"
            Output "= title"
      TREE
    end

    let(:errors) do
      ['unclosed attribute hash']
    end

    it_behaves_like 'a parsed Haml document'

    it 'reports an error when the second attribute group is incomplete' do
      expect(described_class.parse(haml).errors).not_to be_empty
    end
  end

  context 'with an unterminated attribute string' do
    let(:haml) do
      <<~HAML.chomp
        %p(title="broken)
        %h2=title
      HAML
    end

    let(:tree) do
      <<~TREE
        Document
          Tag "p"
          Tag "h2"
            Output "= title"
      TREE
    end

    let(:errors) do
      ['invalid attribute list']
    end

    it_behaves_like 'a parsed Haml document'

    it 'reports an error for incomplete HTML attributes' do
      result = described_class.parse(haml)
      expect(result.errors.size).to eq(1)
    end
  end

  context 'with object reference [user["]"]]' do
    let(:haml) do
      '%p[user["]"]] hi'
    end

    let(:result) do
      described_class.parse(haml)
    end

    it 'locates the entire reference and its content' do
      node = result.document.body.first.attributes.first
      expect(result).to be_success
      expect(node).to be_a(Hamli::ObjectReferenceNode)
      expect(node.slice).to eq('[user["]"]]')
      expect(node.content_location.slice).to eq('[user["]"]]'[1...-1])
    end

    it 'keeps the following text separate' do
      expect(result.document.body.first.body.first.slice).to eq('hi')
    end
  end

  context 'with object reference [user["["]]' do
    let(:haml) do
      '%p[user["["]] hi'
    end

    let(:result) do
      described_class.parse(haml)
    end

    it 'locates the entire reference and its content' do
      node = result.document.body.first.attributes.first
      expect(result).to be_success
      expect(node).to be_a(Hamli::ObjectReferenceNode)
      expect(node.slice).to eq('[user["["]]')
      expect(node.content_location.slice).to eq('[user["["]]'[1...-1])
    end

    it 'keeps the following text separate' do
      expect(result.document.body.first.body.first.slice).to eq('hi')
    end
  end

  context 'with object reference [users[keys[0]], :row]' do
    let(:haml) do
      '%p[users[keys[0]], :row] hi'
    end

    let(:result) do
      described_class.parse(haml)
    end

    it 'locates the entire reference and its content' do
      node = result.document.body.first.attributes.first
      expect(result).to be_success
      expect(node).to be_a(Hamli::ObjectReferenceNode)
      expect(node.slice).to eq('[users[keys[0]], :row]')
      expect(node.content_location.slice).to eq('[users[keys[0]], :row]'[1...-1])
    end

    it 'keeps the following text separate' do
      expect(result.document.body.first.body.first.slice).to eq('hi')
    end
  end

  context 'with unclosed object reference [user["]' do
    let(:haml) do
      "%p[user[\"]\n%em next"
    end

    let(:tree) do
      <<~TREE
        Document
          Tag "p"
          Tag "em"
            Text "next"
      TREE
    end

    let(:errors) do
      ['unclosed object reference']
    end

    let(:result) do
      described_class.parse(haml)
    end

    it_behaves_like 'a parsed Haml document'

    it 'reports the opening bracket' do
      expect(result).not_to be_success
      expect(result.errors.map(&:message)).to eq(['unclosed object reference'])
      expect(result.errors.first.location.start_byte_offset).to eq(2)
      expect(result.errors.first.location.slice).to eq('[')
    end

    it 'skips the incomplete reference and resumes on the next line' do
      expect(result.document.body.first.attributes).to be_empty
      expect(result.document.body.last.body.first.slice).to eq('next')
    end
  end

  context 'with unclosed object reference [user["]"]' do
    let(:haml) do
      "%p[user[\"]\"]\n%em next"
    end

    let(:tree) do
      <<~TREE
        Document
          Tag "p"
          Tag "em"
            Text "next"
      TREE
    end

    let(:errors) do
      ['unclosed object reference']
    end

    let(:result) do
      described_class.parse(haml)
    end

    it_behaves_like 'a parsed Haml document'

    it 'reports the opening bracket' do
      expect(result).not_to be_success
      expect(result.errors.map(&:message)).to eq(['unclosed object reference'])
      expect(result.errors.first.location.start_byte_offset).to eq(2)
      expect(result.errors.first.location.slice).to eq('[')
    end

    it 'skips the incomplete reference and resumes on the next line' do
      expect(result.document.body.first.attributes).to be_empty
      expect(result.document.body.last.body.first.slice).to eq('next')
    end
  end

  context 'with unclosed object reference [users[0]' do
    let(:haml) do
      "%p[users[0]\n%em next"
    end

    let(:tree) do
      <<~TREE
        Document
          Tag "p"
          Tag "em"
            Text "next"
      TREE
    end

    let(:errors) do
      ['unclosed object reference']
    end

    let(:result) do
      described_class.parse(haml)
    end

    it_behaves_like 'a parsed Haml document'

    it 'reports the opening bracket' do
      expect(result).not_to be_success
      expect(result.errors.map(&:message)).to eq(['unclosed object reference'])
      expect(result.errors.first.location.start_byte_offset).to eq(2)
      expect(result.errors.first.location.slice).to eq('[')
    end

    it 'skips the incomplete reference and resumes on the next line' do
      expect(result.document.body.first.attributes).to be_empty
      expect(result.document.body.last.body.first.slice).to eq('next')
    end
  end

  context 'with an incomplete object reference expression' do
    let(:haml) do
      <<~HAML.chomp
        %p[user.fetch(] hi
      HAML
    end

    let(:tree) do
      <<~TREE
        Document
          Tag "p"
      TREE
    end

    let(:errors) do
      ['invalid object reference']
    end

    it_behaves_like 'a parsed Haml document'

    it 'rejects an incomplete expression inside a closed object reference' do
      result = described_class.parse(haml)
      expect(result.errors.map(&:message)).to eq(['invalid object reference'])
      expect(result.errors.first.location.slice).to eq('[user.fetch(]')
      expect(result.document.body.first.attributes).to be_empty
    end
  end

  context 'with embedded Ruby in HTML attributes' do
    let(:haml) do
      <<~'HAML'.chomp
        %a(href=@url title="名前 #{user["name"]} \#{literal}" disabled lang=language)
      HAML
    end

    let(:tree) do
      <<~'TREE'
        Document
          Tag "a"
            HtmlAttributes "(href=@url title=\"名前 \#{user[\"name\"]} \\\#{literal}\" disabled lang=language)"
              HtmlAttribute "href"
                RubyExpression "@url"
              HtmlAttribute "title"
                InterpolatedString "\"名前 \#{user[\"name\"]} \\\#{literal}\""
                  Interpolation "\#{user[\"name\"]}"
              HtmlAttribute "disabled"
              HtmlAttribute "lang"
                RubyExpression "language"
      TREE
    end

    it_behaves_like 'a parsed Haml document'

    it 'retains expressions inside HTML attributes in source order' do
      group = described_class.parse(haml).document.body.first.attributes.first
      expect(group.each_descendant(type: Hamli::RubyExpressionNode).map { |node| node.content_location.slice }).to eq(['@url', 'user["name"]', 'language'])
    end
  end

  context 'with a missing multiline value' do
    let(:haml) do
      <<~HAML.chomp
        %p(foo='bar'
          baz=)
      HAML
    end

    let(:tree) do
      <<~TREE
        Document
          Tag "p"
      TREE
    end

    let(:errors) do
      ['invalid attribute list', 'unexpected indentation']
    end

    it_behaves_like 'a parsed Haml document'

    it 'points to the missing value after a multiline attribute name' do
      result = described_class.parse(haml)

      expect(result.errors.first.location.start_line).to eq(2)
      expect(result.errors.first.location.start_character_column).to eq(6)
    end
  end

  context 'with an implicit div and id' do
    let(:haml) do
      <<~HAML
        #a
      HAML
    end

    let(:tree) do
      <<~TREE
        Document
          Tag "div"
            Id "#a"
      TREE
    end

    it_behaves_like 'a parsed Haml document'
  end

  context 'with an implicit div and class' do
    let(:haml) do
      <<~HAML
        .a
      HAML
    end

    let(:tree) do
      <<~TREE
        Document
          Tag "div"
            Class ".a"
      TREE
    end

    it_behaves_like 'a parsed Haml document'
  end

  context 'with class and id shortcuts' do
    let(:haml) do
      <<~HAML
        .a#b
      HAML
    end

    let(:tree) do
      <<~TREE
        Document
          Tag "div"
            Class ".a"
            Id "#b"
      TREE
    end

    it_behaves_like 'a parsed Haml document'
  end

  context 'with a hash attribute' do
    let(:haml) do
      <<~HAML
        %div{ :a => b }
      HAML
    end

    let(:tree) do
      <<~TREE
        Document
          Tag "div"
            HashAttributes "{ :a => b }"
      TREE
    end

    it_behaves_like 'a parsed Haml document'
  end

  context 'with a nested attribute hash' do
    let(:haml) do
      <<~HAML
        %div{ :data => { a => b } }
      HAML
    end

    let(:tree) do
      <<~TREE
        Document
          Tag "div"
            HashAttributes "{ :data => { a => b } }"
      TREE
    end

    it_behaves_like 'a parsed Haml document'
  end

  context 'with a multiline attribute hash' do
    let(:haml) do
      <<~HAML
        %div{ :a => b,
              :c => d}
      HAML
    end

    let(:tree) do
      <<~'TREE'
        Document
          Tag "div"
            HashAttributes "{ :a => b,\n      :c => d}"
      TREE
    end

    it_behaves_like 'a parsed Haml document'
  end

  context 'with a boolean HTML attribute' do
    let(:haml) do
      <<~HAML
        %div(a)
      HAML
    end

    let(:tree) do
      <<~TREE
        Document
          Tag "div"
            HtmlAttributes "(a)"
              HtmlAttribute "a"
      TREE
    end

    it_behaves_like 'a parsed Haml document'
  end

  context 'with a local variable attribute' do
    let(:haml) do
      <<~HAML
        %div(a=b)
      HAML
    end

    let(:tree) do
      <<~TREE
        Document
          Tag "div"
            HtmlAttributes "(a=b)"
              HtmlAttribute "a"
                RubyExpression "b"
      TREE
    end

    it_behaves_like 'a parsed Haml document'
  end

  context 'with a class variable attribute' do
    let(:haml) do
      <<~HAML
        %div(a=@@b)
      HAML
    end

    let(:tree) do
      <<~TREE
        Document
          Tag "div"
            HtmlAttributes "(a=@@b)"
              HtmlAttribute "a"
                RubyExpression "@@b"
      TREE
    end

    it_behaves_like 'a parsed Haml document'
  end

  context 'with an instance variable attribute' do
    let(:haml) do
      <<~HAML
        %div(a=@b)
      HAML
    end

    let(:tree) do
      <<~TREE
        Document
          Tag "div"
            HtmlAttributes "(a=@b)"
              HtmlAttribute "a"
                RubyExpression "@b"
      TREE
    end

    it_behaves_like 'a parsed Haml document'
  end

  context 'with a global variable attribute' do
    let(:haml) do
      <<~HAML
        %div(a=$b)
      HAML
    end

    let(:tree) do
      <<~TREE
        Document
          Tag "div"
            HtmlAttributes "(a=$b)"
              HtmlAttribute "a"
                RubyExpression "$b"
      TREE
    end

    it_behaves_like 'a parsed Haml document'
  end

  context 'with two HTML attributes' do
    let(:haml) do
      <<~HAML
        %div(key1=value1 key2=value2)
      HAML
    end

    let(:tree) do
      <<~TREE
        Document
          Tag "div"
            HtmlAttributes "(key1=value1 key2=value2)"
              HtmlAttribute "key1"
                RubyExpression "value1"
              HtmlAttribute "key2"
                RubyExpression "value2"
      TREE
    end

    it_behaves_like 'a parsed Haml document'
  end

  context 'with multiline HTML attributes' do
    let(:haml) do
      <<~HAML
        %div(key1=value1
             key2=value2)
      HAML
    end

    let(:tree) do
      <<~'TREE'
        Document
          Tag "div"
            HtmlAttributes "(key1=value1\n     key2=value2)"
              HtmlAttribute "key1"
                RubyExpression "value1"
              HtmlAttribute "key2"
                RubyExpression "value2"
      TREE
    end

    it_behaves_like 'a parsed Haml document'
  end

  context 'with a quoted attribute' do
    let(:haml) do
      <<~HAML
        %div(a="b")
      HAML
    end

    let(:tree) do
      <<~'TREE'
        Document
          Tag "div"
            HtmlAttributes "(a=\"b\")"
              HtmlAttribute "a"
                String "\"b\""
      TREE
    end

    it_behaves_like 'a parsed Haml document'
  end

  context 'with a closing brace inside a quoted attribute' do
    let(:haml) do
      <<~HAML
        %div(@a.b="}")
      HAML
    end

    let(:tree) do
      <<~'TREE'
        Document
          Tag "div"
            HtmlAttributes "(@a.b=\"}\")"
              HtmlAttribute "@a.b"
                String "\"}\""
      TREE
    end

    it_behaves_like 'a parsed Haml document'
  end

  context 'with an object reference and prefix' do
    let(:haml) do
      <<~HAML
        %div[@user, :greeting]
      HAML
    end

    let(:tree) do
      <<~TREE
        Document
          Tag "div"
            ObjectReference "[@user, :greeting]"
      TREE
    end

    it_behaves_like 'a parsed Haml document'
  end

  context 'with an object reference and a hash' do
    let(:haml) do
      <<~HAML
        %div[user]{:class => 'alpha bravo'}
      HAML
    end

    let(:tree) do
      <<~TREE
        Document
          Tag "div"
            ObjectReference "[user]"
            HashAttributes "{:class => 'alpha bravo'}"
      TREE
    end

    it_behaves_like 'a parsed Haml document'
  end

  context 'with an unescaped output marker' do
    let(:haml) do
      <<~HAML.chomp
        %p!= name
      HAML
    end

    let(:tree) do
      <<~TREE
        Document
          Tag "p"
            Output "!= name"
      TREE
    end

    it_behaves_like 'a parsed Haml document'

    it 'exposes script operators without changing the content span' do
      node = described_class.parse(haml).document.body.first.body.first

      expect(node.operator).to eq('!=')
      expect(node.operator_location.slice).to eq('!=')
      expect(node.slice).to eq('name')
    end
  end

  context 'with missing expressions' do
    let(:haml) do
      "%p=  \r\n= title\r\n~"
    end

    let(:tree) do
      <<~TREE
        Document
          Tag "p"
          Output "= title"
      TREE
    end

    let(:errors) do
      ['expected Ruby expression', 'expected Ruby expression']
    end

    it_behaves_like 'a parsed Haml document'

    it 'points to the marker of a missing expression without consuming the next line' do
      result = described_class.parse(haml)
      expect(result.errors.map { |error| error.location.slice }).to eq(%w[= ~])
      expect(result.document.each_descendant(type: Hamli::ScriptNode).map(&:slice)).to eq(['title'])
    end
  end

  context 'with percent literals and symbols' do
    let(:haml) do
      <<~HAML.chomp
        - %i(one two).each do |item|
          = :symbol
      HAML
    end

    let(:tree) do
      <<~TREE
        Document
          Control "- %i(one two).each do |item|"
            Output "= :symbol"
      TREE
    end

    it_behaves_like 'a parsed Haml document'

    it 'allows Ruby percent literals and symbols after script markers' do
      tree = described_class.parse(haml).document
      expect(tree.each_descendant(type: Hamli::ScriptNode).map(&:slice)).to eq(['%i(one two).each do |item|', ':symbol'])
    end
  end

  context 'with the != output marker' do
    let(:haml) do
      '%p!=title'
    end

    it 'retains != as the output marker' do
      output = described_class.parse(haml).document.body.first.body.first
      expect(output.operator_location.slice).to eq('!=')
      expect(output.slice).to eq('title')
    end
  end

  context 'with the &= output marker' do
    let(:haml) do
      '%p&=title'
    end

    it 'retains &= as the output marker' do
      output = described_class.parse(haml).document.body.first.body.first
      expect(output.operator_location.slice).to eq('&=')
      expect(output.slice).to eq('title')
    end
  end

  context 'with the ~ output marker' do
    let(:haml) do
      '%p~title'
    end

    it 'retains ~ as the output marker' do
      output = described_class.parse(haml).document.body.first.body.first
      expect(output.operator_location.slice).to eq('~')
      expect(output.slice).to eq('title')
    end
  end

  context 'with the !~ output marker' do
    let(:haml) do
      '%p!~title'
    end

    it 'retains !~ as the output marker' do
      output = described_class.parse(haml).document.body.first.body.first
      expect(output.operator_location.slice).to eq('!~')
      expect(output.slice).to eq('title')
    end
  end

  context 'with the &~ output marker' do
    let(:haml) do
      '%p&~title'
    end

    it 'retains &~ as the output marker' do
      output = described_class.parse(haml).document.body.first.body.first
      expect(output.operator_location.slice).to eq('&~')
      expect(output.slice).to eq('title')
    end
  end

  context 'with block parameters' do
    let(:haml) do
      <<~HAML.chomp
        = helper do |item|
          = item
      HAML
    end

    let(:tree) do
      <<~TREE
        Document
          Output "= helper do |item|"
            Output "= item"
      TREE
    end

    it_behaves_like 'a parsed Haml document'

    it 'accepts an output block with parameters' do
      expect(described_class.parse(haml)).to be_success
    end
  end

  context 'with a Ruby expression' do
    let(:haml) do
      <<~HAML
        = a
      HAML
    end

    let(:tree) do
      <<~TREE
        Document
          Output "= a"
      TREE
    end

    it_behaves_like 'a parsed Haml document'
  end

  context 'with a comma continuation' do
    let(:haml) do
      <<~HAML
        = a,
            b
      HAML
    end

    let(:tree) do
      <<~TREE
        Document
          Output "= a, b"
      TREE
    end

    it_behaves_like 'a parsed Haml document'
  end

  context 'with a blank line after a comma' do
    let(:haml) do
      <<~HAML
        = a,

          b
      HAML
    end

    let(:tree) do
      <<~TREE
        Document
          Output "= a, b"
      TREE
    end

    it_behaves_like 'a parsed Haml document'
  end

  context 'with escaped output' do
    let(:haml) do
      <<~HAML
        &= a
      HAML
    end

    let(:tree) do
      <<~TREE
        Document
          Output "&= a"
      TREE
    end

    it_behaves_like 'a parsed Haml document'
  end

  context 'with unescaped output' do
    let(:haml) do
      <<~HAML
        != a
      HAML
    end

    let(:tree) do
      <<~TREE
        Document
          Output "!= a"
      TREE
    end

    it_behaves_like 'a parsed Haml document'
  end

  context 'with preserved output' do
    let(:haml) do
      <<~HAML
        ~ a
      HAML
    end

    let(:tree) do
      <<~TREE
        Document
          Output "~ a"
      TREE
    end

    it_behaves_like 'a parsed Haml document'
  end

  context 'with an orphan else after a comment' do
    let(:haml) do
      "%p\r\n  -# note\r\n  - else"
    end

    let(:tree) do
      <<~TREE
        Document
          Tag "p"
            HamlComment "-# note"
            Control "- else"
      TREE
    end

    let(:errors) do
      ['unexpected else']
    end

    it_behaves_like 'a parsed Haml document'

    it 'locates an orphan else after a silent comment' do
      error = described_class.parse(haml).errors.first

      expect(error.message).to eq('unexpected else')
      expect(error.location).to have_attributes(slice: 'else', start_line: 3, start_character_column: 4)
    end
  end

  context 'with an orphan else with invalid children' do
    let(:haml) do
      <<~HAML.chomp
        - else
          - end
      HAML
    end

    let(:tree) do
      <<~TREE
        Document
          Control "- else"
      TREE
    end

    let(:errors) do
      ['unexpected else', 'explicit end']
    end

    it_behaves_like 'a parsed Haml document'

    it 'reports an orphan else before errors in its children' do
      errors = described_class.parse(haml).errors

      expect(errors.map(&:message)).to eq(['unexpected else', 'explicit end'])
    end
  end

  context 'with a comment before else' do
    let(:haml) do
      "- if ok\r\n  日本語\r\n-# note\r\n- else\r\n  no"
    end

    let(:tree) do
      <<~TREE
        Document
          Control "- if ok"
            Text "日本語"
          HamlComment "-# note"
          Control "- else"
            Text "no"
      TREE
    end

    it_behaves_like 'a parsed Haml document'

    it 'accepts an else across silent comments' do
      expect(described_class.parse(haml).errors).to be_empty
    end
  end

  context 'with a silent script' do
    let(:haml) do
      <<~HAML
        - a
      HAML
    end

    let(:tree) do
      <<~TREE
        Document
          Control "- a"
      TREE
    end

    it_behaves_like 'a parsed Haml document'
  end

  context 'with a pipe continuation' do
    let(:haml) do
      <<~HAML
        - a |
          b |
      HAML
    end

    let(:tree) do
      <<~TREE
        Document
          Control "- a b"
      TREE
    end

    it_behaves_like 'a parsed Haml document'
  end

  context 'with continued Ruby followed by output' do
    let(:haml) do
      <<~HAML
        - a + |
          b |
        = c
      HAML
    end

    let(:tree) do
      <<~TREE
        Document
          Control "- a + b"
          Output "= c"
      TREE
    end

    it_behaves_like 'a parsed Haml document'
  end

  context 'with a block parameter' do
    let(:haml) do
      <<~HAML
        - a do |b|
      HAML
    end

    let(:tree) do
      <<~TREE
        Document
          Control "- a do |b|"
      TREE
    end

    it_behaves_like 'a parsed Haml document'
  end

  context 'with nested siblings in a Ruby block' do
    let(:haml) do
      <<~HAML
        - a do |b|
          .row
            .cell
          .row
            .cell
      HAML
    end

    let(:tree) do
      <<~TREE
        Document
          Control "- a do |b|"
            Tag "div"
              Class ".row"
              Tag "div"
                Class ".cell"
            Tag "div"
              Class ".row"
              Tag "div"
                Class ".cell"
      TREE
    end

    it_behaves_like 'a parsed Haml document'
  end

  context 'with indented content after empty and inline comments' do
    let(:haml) do
      <<~HAML
        /
          %p hidden
        / inline
          %p invalid
        %footer
      HAML
    end

    let(:tree) do
      <<~TREE
        Document
          HtmlComment "/"
            Tag "p"
              Text "hidden"
          HtmlComment "/ inline"
          Tag "footer"
      TREE
    end

    let(:errors) do
      ['unexpected indentation']
    end

    it_behaves_like 'a parsed Haml document'
  end

  context 'with a continued comment' do
    let(:comment_source) do
      "/ \u65e5 |\r\n  \#{name} |"
    end

    let(:haml) do
      "%p before\r\n#{comment_source}\r\n%p after"
    end

    let(:tree) do
      <<~'TREE'
        Document
          Tag "p"
            Text "before"
          HtmlComment "/ 日 |\r\n  \#{name} |"
            InterpolatedText "日 |\r\n  \#{name} |"
              Interpolation "\#{name}"
          Tag "p"
            Text "after"
      TREE
    end

    it_behaves_like 'a parsed Haml document'

    it 'retains the original ranges of a continued comment and its interpolation' do
      comment, sibling = described_class.parse(haml).document.body.drop(1)
      expect(comment.slice).to eq(comment_source)
      expect(comment.content.body.first.slice).to eq('#{name}')
      expect([comment, comment.content.body.first, sibling].map { |node| node.location.start_line }).to eq([2, 3, 4])
    end
  end

  context 'with a continued conditional comment' do
    let(:comment_source) do
      "/[[日本 IE]] |\r\n  \#{name} |"
    end

    let(:haml) do
      "%p before\r\n#{comment_source}\r\n%p after"
    end

    let(:tree) do
      <<~'TREE'
        Document
          Tag "p"
            Text "before"
          HtmlComment "/[[日本 IE]] |\r\n  \#{name} |"
            InterpolatedText "\#{name} |"
              Interpolation "\#{name}"
          Tag "p"
            Text "after"
      TREE
    end

    it_behaves_like 'a parsed Haml document'

    it 'retains the original ranges of a nested conditional comment and its interpolation' do
      comment, sibling = described_class.parse(haml).document.body.drop(1)
      expect([comment.slice, comment.condition, comment.content.body.first.slice]).to eq([comment_source, '[[日本 IE]]', '#{name}'])
      expect([comment, comment.content.body.first, sibling].map { |node| node.location.start_line }).to eq([2, 3, 4])
      expect(comment.content.body.first.location.start_character_column).to eq(2)
    end
  end

  context 'with a nested conditional comment' do
    let(:haml) do
      <<~HAML.chomp
        /[[if IE]]
          %span hello
          world
        %p after
      HAML
    end

    let(:tree) do
      <<~TREE
        Document
          HtmlComment "/[[if IE]]"
            Tag "span"
              Text "hello"
            Text "world"
          Tag "p"
            Text "after"
      TREE
    end

    it_behaves_like 'a parsed Haml document'

    it 'keeps the children of a nested conditional comment inside it' do
      comment, sibling = described_class.parse(haml).document.body
      expect(comment.body.map { |node| node.location.start_line }).to eq([2, 3])
      expect(comment.body.first).to be_a(Hamli::TagNode)
      expect(comment.condition).to eq('[[if IE]]')
      expect(sibling.location.start_line).to eq(4)
    end
  end

  context 'with both HTML and silent comments' do
    let(:haml) do
      <<~HAML.chomp
        /[if IE]
          %p= title
        -# hidden
          %p= ignored
      HAML
    end

    let(:tree) do
      <<~'TREE'
        Document
          HtmlComment "/[if IE]"
            Tag "p"
              Output "= title"
          HamlComment "-# hidden\n  %p= ignored"
      TREE
    end

    it_behaves_like 'a parsed Haml document'

    it 'distinguishes HTML comments from silent comments' do
      tree = described_class.parse(haml).document
      expect(tree.body.map(&:class)).to eq([Hamli::HtmlCommentNode, Hamli::HamlCommentNode])
      expect(tree.each_descendant(type: Hamli::OutputNode).map(&:slice)).to eq(['title'])
    end
  end

  context 'with an inline HTML comment' do
    let(:haml) do
      <<~HAML
        / a
      HAML
    end

    let(:tree) do
      <<~TREE
        Document
          HtmlComment "/ a"
      TREE
    end

    it_behaves_like 'a parsed Haml document'
  end

  context 'with a nested tag' do
    let(:haml) do
      <<~HAML
        /
          %div a
      HAML
    end

    let(:tree) do
      <<~TREE
        Document
          HtmlComment "/"
            Tag "div"
              Text "a"
      TREE
    end

    it_behaves_like 'a parsed Haml document'
  end

  context 'with a conditional comment' do
    let(:haml) do
      <<~HAML
        /[if IE]
          %div a
      HAML
    end

    let(:tree) do
      <<~TREE
        Document
          HtmlComment "/[if IE]"
            Tag "div"
              Text "a"
      TREE
    end

    it_behaves_like 'a parsed Haml document'
  end

  context 'with blank lines inside a silent comment' do
    let(:comment_source) do
      "-# hidden\r\n    %p{\r\n\r\n    = ignored"
    end

    let(:haml) do
      "%article\r\n  #{comment_source}\r\n  %p= title"
    end

    let(:tree) do
      <<~'TREE'
        Document
          Tag "article"
            HamlComment "-# hidden\r\n    %p{\r\n\r\n    = ignored"
            Tag "p"
              Output "= title"
      TREE
    end

    it_behaves_like 'a parsed Haml document'

    it 'retains the entire silent block including blank lines and resumes at a sibling' do
      result = described_class.parse(haml)
      expect(result.errors).to be_empty
      expect(result.document.body.first.body.map(&:slice)).to eq([comment_source, '%p'])
      expect(result.document.each_descendant(type: Hamli::ScriptNode).map(&:slice)).to eq(['title'])
    end
  end

  context 'with inline and empty silent comments' do
    let(:haml) do
      <<~HAML.chomp
        -# locals: (name:)
        -#
      HAML
    end

    let(:tree) do
      <<~TREE
        Document
          HamlComment "-# locals: (name:)"
          HamlComment "-#"
      TREE
    end

    it_behaves_like 'a parsed Haml document'

    it 'keeps inline and empty silent comments as leaves' do
      tree = described_class.parse(haml).document
      expect(tree.body.map(&:class)).to eq([Hamli::HamlCommentNode, Hamli::HamlCommentNode])
      expect(tree.body.map(&:slice)).to eq(['-# locals: (name:)', '-#'])
      expect(tree.body.first.children).to be_empty
    end
  end

  context 'with Ruby and Haml comments' do
    let(:haml) do
      <<~HAML.chomp
        - # rubocop:disable Style/StringLiterals
        -# hidden
      HAML
    end

    let(:tree) do
      <<~TREE
        Document
          Control "- # rubocop:disable Style/StringLiterals"
          HamlComment "-# hidden"
      TREE
    end

    it_behaves_like 'a parsed Haml document'

    it 'distinguishes Ruby comments from silent Haml comments' do
      result = described_class.parse(haml)
      expect(result.errors).to be_empty
      expect(result.document.body.map(&:class)).to eq([Hamli::ControlNode, Hamli::HamlCommentNode])
      expect(result.document.body.first.ruby_source).to eq('# rubocop:disable Style/StringLiterals')
    end
  end

  context 'with an inline Haml comment' do
    let(:haml) do
      <<~HAML
        -# a
      HAML
    end

    let(:tree) do
      <<~TREE
        Document
          HamlComment "-# a"
      TREE
    end

    it_behaves_like 'a parsed Haml document'
  end

  context 'with an indented Haml comment' do
    let(:haml) do
      <<~HAML
        -#
          a
            b
      HAML
    end

    let(:tree) do
      <<~'TREE'
        Document
          HamlComment "-#\n  a\n    b"
      TREE
    end

    it_behaves_like 'a parsed Haml document'
  end

  context 'with an uppercase filter after multibyte text' do
    let(:haml) do
      "日本語\r\n:CSS\n  a {}"
    end

    let(:tree) do
      <<~TREE
        Document
          Text "日本語"
          Filter "css"
      TREE
    end

    it_behaves_like 'a parsed Haml document'

    it 'locates the original filter name after multibyte text' do
      node = described_class.parse(haml).document.body.last

      expect(node.name).to eq('css')
      expect(node.name_location.slice).to eq('CSS')
      expect(node.name_location.start_line).to eq(2)
    end
  end

  context 'with mixed whitespace in filter text' do
    let(:haml) do
      "%p\n  :plain\n    text\n    \tmore"
    end

    let(:tree) do
      <<~TREE
        Document
          Tag "p"
            Filter "plain"
      TREE
    end

    it_behaves_like 'a parsed Haml document'

    it 'allows mixed whitespace after the filter indentation' do
      expect(described_class.parse(haml)).to be_success
    end
  end

  context 'with CSS containing an equals sign' do
    let(:haml) do
      ":css\r\n  .class {\r\n    =ignored\r\n  }\r\n%p=title"
    end

    let(:tree) do
      <<~TREE
        Document
          Filter "css"
          Tag "p"
            Output "= title"
      TREE
    end

    it_behaves_like 'a parsed Haml document'

    it 'does not inspect the body of a filter' do
      tree = described_class.parse(haml).document
      expect(tree.body.first.name).to eq('css')
      expect(tree.body.first.slice).to end_with('  }')
      expect(tree.each_descendant(type: Hamli::OutputNode).map(&:slice)).to eq(['title'])
    end
  end

  context 'with JavaScript containing tag-like text' do
    let(:haml) do
      <<~'HAML'.chomp
        :javascript
          %p=ignored
          say("#{user.name}", "\#{ignored}")
        %p=title
      HAML
    end

    let(:tree) do
      <<~'TREE'
        Document
          Filter "javascript"
            Interpolation "\#{user.name}"
          Tag "p"
            Output "= title"
      TREE
    end

    it_behaves_like 'a parsed Haml document'

    it 'finds Ruby inside a JavaScript filter without interpreting its body as tags' do
      tree = described_class.parse(haml).document
      expect(tree.body.first.children.map(&:slice)).to eq(['#{user.name}'])
      expect(tree.body.first.children.first.location.start_line).to eq(3)
      expect(tree.each_descendant(type: Hamli::OutputNode).map(&:slice)).to eq(['title'])
    end
  end

  context 'with a Ruby filter' do
    let(:haml) do
      <<~'HAML'.chomp
        :ruby
          puts "#{user.name}"
      HAML
    end

    let(:tree) do
      <<~TREE
        Document
          Filter "ruby"
      TREE
    end

    it_behaves_like 'a parsed Haml document'

    it 'leaves Ruby string interpolation to the Ruby parser' do
      filter = described_class.parse(haml).document.body.first
      expect(filter.children).to be_empty
    end
  end

  context 'with plain JavaScript' do
    let(:haml) do
      <<~HAML
        :javascript
          a
      HAML
    end

    let(:tree) do
      <<~TREE
        Document
          Filter "javascript"
      TREE
    end

    it_behaves_like 'a parsed Haml document'
  end

  context 'with multiline interpolation' do
    let(:haml) do
      <<~'HAML'
        :javascript
          #{a(
            b
          )}
      HAML
    end

    let(:tree) do
      <<~'TREE'
        Document
          Filter "javascript"
            Interpolation "\#{a(\n    b\n  )}"
      TREE
    end

    it_behaves_like 'a parsed Haml document'
  end

  context 'with a doctype before a sibling' do
    let(:haml) do
      <<~HAML.chomp
        !!! XML
        !!! 5
        !=
      HAML
    end

    let(:tree) do
      <<~TREE
        Document
          Doctype "!!! XML"
          Doctype "!!! 5"
      TREE
    end

    let(:errors) do
      ['expected Ruby expression']
    end

    it_behaves_like 'a parsed Haml document'

    it 'preserves doctype spelling without swallowing other output syntax' do
      result = described_class.parse(haml)
      expect(result.document.body.map(&:class)).to eq([Hamli::DoctypeNode, Hamli::DoctypeNode])
      expect(result.document.body.map(&:slice)).to eq(['!!! XML', '!!! 5'])
      expect(result.errors.map { |error| error.location.slice }).to eq(['!='])
    end
  end

  context 'with an indented doctype child' do
    let(:haml) do
      <<~HAML.chomp
        !!!
          %p
      HAML
    end

    let(:tree) do
      <<~TREE
        Document
          Doctype "!!!"
      TREE
    end

    let(:errors) do
      ['unexpected indentation']
    end

    it_behaves_like 'a parsed Haml document'

    it 'rejects children of a doctype' do
      expect(described_class.parse(haml)).not_to be_success
    end
  end

  context 'with a doctype with extra spaces' do
    let(:haml) do
      "!!!  Strict  \r\n"
    end

    let(:tree) do
      <<~TREE
        Document
          Doctype "!!!  Strict  "
      TREE
    end

    it_behaves_like 'a parsed Haml document'

    it 'keeps the original spelling of a normalized doctype' do
      node = described_class.parse(haml).document.body.first

      expect(node.type).to eq('strict')
      expect(node.type_location.slice).to eq('Strict')
      expect(node.type_location.start_character_column).to eq(5)
    end
  end

  context 'with an unspecified doctype' do
    let(:haml) do
      <<~HAML.chomp
        !!!
      HAML
    end

    let(:tree) do
      <<~TREE
        Document
          Doctype "!!!"
      TREE
    end

    it_behaves_like 'a parsed Haml document'

    it 'leaves an omitted doctype unspecified' do
      node = described_class.parse(haml).document.body.first

      expect(node.type).to be_nil
      expect(node.type_location).to be_nil
    end
  end

  context 'with a space before an equals sign' do
    let(:haml) do
      <<~HAML.chomp
        %p = foo
      HAML
    end

    let(:tree) do
      <<~TREE
        Document
          Tag "p"
            Text "= foo"
      TREE
    end

    it_behaves_like 'a parsed Haml document'

    it 'keeps an equals sign after a space as text' do
      content = described_class.parse(haml).document.children.first.body.first
      expect(content).to be_a(Hamli::TextNode)
      expect(content.location.slice).to eq('= foo')
    end
  end

  context 'with explicit interpolated text' do
    let(:haml) do
      <<~'HAML'.chomp
        %p&==  Hello #{name}
      HAML
    end

    let(:tree) do
      <<~'TREE'
        Document
          Tag "p"
            InterpolatedText "Hello \#{name}"
              Interpolation "\#{name}"
      TREE
    end

    it_behaves_like 'a parsed Haml document'

    it 'distinguishes the text operator from the interpolation content' do
      node = described_class.parse(haml).document.body.first.body.first

      expect(node.operator).to eq('&==')
      expect(node.operator_location.start_character_column).to eq(2)
      expect(node.slice).to eq('Hello #{name}')
    end
  end

  context 'with ordinary interpolation' do
    let(:haml) do
      <<~'HAML'.chomp
        %p Hello #{name}
      HAML
    end

    let(:tree) do
      <<~'TREE'
        Document
          Tag "p"
            InterpolatedText "Hello \#{name}"
              Interpolation "\#{name}"
      TREE
    end

    it_behaves_like 'a parsed Haml document'

    it 'leaves ordinary interpolation without an operator' do
      node = described_class.parse(haml).document.body.first.body.first

      expect(node.operator).to be_nil
      expect(node.operator_location).to be_nil
    end
  end

  context 'with a standalone ! operator' do
    let(:haml) do
      "日本語\n! Hello"
    end

    it 'exposes the ! operator of plain text at the start of a line' do
      node = described_class.parse(haml).document.body.last

      expect(node).to be_a(Hamli::TextNode)
      expect(node.operator).to eq('!')
      expect(node.operator_location.start_character_offset).to eq(4)
      expect(node.operator_location.end_character_column).to eq('!'.length)
    end
  end

  context 'with a standalone !== operator' do
    let(:haml) do
      "日本語\n!== Hello"
    end

    it 'exposes the !== operator of plain text at the start of a line' do
      node = described_class.parse(haml).document.body.last

      expect(node).to be_a(Hamli::TextNode)
      expect(node.operator).to eq('!==')
      expect(node.operator_location.start_character_offset).to eq(4)
      expect(node.operator_location.end_character_column).to eq('!=='.length)
    end
  end

  context 'with a standalone & operator' do
    let(:haml) do
      "日本語\n& Hello"
    end

    it 'exposes the & operator of plain text at the start of a line' do
      node = described_class.parse(haml).document.body.last

      expect(node).to be_a(Hamli::TextNode)
      expect(node.operator).to eq('&')
      expect(node.operator_location.start_character_offset).to eq(4)
      expect(node.operator_location.end_character_column).to eq('&'.length)
    end
  end

  context 'with a standalone &== operator' do
    let(:haml) do
      "日本語\n&== Hello"
    end

    it 'exposes the &== operator of plain text at the start of a line' do
      node = described_class.parse(haml).document.body.last

      expect(node).to be_a(Hamli::TextNode)
      expect(node.operator).to eq('&==')
      expect(node.operator_location.start_character_offset).to eq(4)
      expect(node.operator_location.end_character_column).to eq('&=='.length)
    end
  end

  context 'with a standalone == operator' do
    let(:haml) do
      "日本語\n== Hello"
    end

    it 'exposes the == operator of plain text at the start of a line' do
      node = described_class.parse(haml).document.body.last

      expect(node).to be_a(Hamli::TextNode)
      expect(node.operator).to eq('==')
      expect(node.operator_location.start_character_offset).to eq(4)
      expect(node.operator_location.end_character_column).to eq('=='.length)
    end
  end

  context 'with a standalone \\ operator' do
    let(:haml) do
      "日本語\n\\ Hello"
    end

    it 'exposes the \\ operator of plain text at the start of a line' do
      node = described_class.parse(haml).document.body.last

      expect(node).to be_a(Hamli::TextNode)
      expect(node.operator).to eq('\\')
      expect(node.operator_location.start_character_offset).to eq(4)
      expect(node.operator_location.end_character_column).to eq('\\'.length)
    end
  end

  context 'with an inline ! operator' do
    let(:haml) do
      '%p! Hello'
    end

    let(:tree) do
      <<~TREE
        Document
          Tag "p"
            Text "Hello"
      TREE
    end

    it_behaves_like 'a parsed Haml document'

    it 'exposes the ! operator of plain text after a tag' do
      node = described_class.parse(haml).document.body.first.body.first

      expect(node).to be_a(Hamli::TextNode)
      expect(node.operator).to eq('!')
      expect(node.operator_location.start_character_column).to eq(2)
      expect(node.slice).to eq('Hello')
    end
  end

  context 'with an inline !== operator' do
    let(:haml) do
      '%p!== Hello'
    end

    let(:tree) do
      <<~TREE
        Document
          Tag "p"
            Text "Hello"
      TREE
    end

    it_behaves_like 'a parsed Haml document'

    it 'exposes the !== operator of plain text after a tag' do
      node = described_class.parse(haml).document.body.first.body.first

      expect(node).to be_a(Hamli::TextNode)
      expect(node.operator).to eq('!==')
      expect(node.operator_location.start_character_column).to eq(2)
      expect(node.slice).to eq('Hello')
    end
  end

  context 'with an inline & operator' do
    let(:haml) do
      '%p& Hello'
    end

    let(:tree) do
      <<~TREE
        Document
          Tag "p"
            Text "Hello"
      TREE
    end

    it_behaves_like 'a parsed Haml document'

    it 'exposes the & operator of plain text after a tag' do
      node = described_class.parse(haml).document.body.first.body.first

      expect(node).to be_a(Hamli::TextNode)
      expect(node.operator).to eq('&')
      expect(node.operator_location.start_character_column).to eq(2)
      expect(node.slice).to eq('Hello')
    end
  end

  context 'with an inline &== operator' do
    let(:haml) do
      '%p&== Hello'
    end

    let(:tree) do
      <<~TREE
        Document
          Tag "p"
            Text "Hello"
      TREE
    end

    it_behaves_like 'a parsed Haml document'

    it 'exposes the &== operator of plain text after a tag' do
      node = described_class.parse(haml).document.body.first.body.first

      expect(node).to be_a(Hamli::TextNode)
      expect(node.operator).to eq('&==')
      expect(node.operator_location.start_character_column).to eq(2)
      expect(node.slice).to eq('Hello')
    end
  end

  context 'with an inline == operator' do
    let(:haml) do
      '%p== Hello'
    end

    let(:tree) do
      <<~TREE
        Document
          Tag "p"
            Text "Hello"
      TREE
    end

    it_behaves_like 'a parsed Haml document'

    it 'exposes the == operator of plain text after a tag' do
      node = described_class.parse(haml).document.body.first.body.first

      expect(node).to be_a(Hamli::TextNode)
      expect(node.operator).to eq('==')
      expect(node.operator_location.start_character_column).to eq(2)
      expect(node.slice).to eq('Hello')
    end
  end

  context 'with a backslash after a tag' do
    let(:haml) do
      <<~'HAML'.chomp
        %p\= Hello
      HAML
    end

    let(:tree) do
      <<~'TREE'
        Document
          Tag "p"
            Text "\\= Hello"
      TREE
    end

    it_behaves_like 'a parsed Haml document'

    it 'treats a backslash after a tag as text' do
      node = described_class.parse(haml).document.body.first.body.first

      expect(node.operator).to be_nil
      expect(node.slice).to eq('\\= Hello')
    end
  end

  context 'with plain text in several positions' do
    let(:haml) do
      <<~HAML.chomp
        Hello
        %p Hello
        %p == Hello
      HAML
    end

    let(:tree) do
      <<~TREE
        Document
          Text "Hello"
          Tag "p"
            Text "Hello"
          Tag "p"
            Text "== Hello"
      TREE
    end

    it_behaves_like 'a parsed Haml document'

    it 'leaves plain text without an operator' do
      nodes = described_class.parse(haml).document.each_descendant(type: Hamli::TextNode).to_a

      expect(nodes.size).to eq(3)
      expect(nodes.map(&:operator)).to all(be_nil)
      expect(nodes.map(&:operator_location)).to all(be_nil)
    end
  end

  context 'with escaped text and trailing spaces' do
    let(:haml) do
      "&nbsp;\n\\- literal\n%ul  \n  %li Item"
    end

    let(:tree) do
      <<~TREE
        Document
          Text "&nbsp;"
          Text "- literal"
          Tag "ul"
            Tag "li"
              Text "Item"
      TREE
    end

    it_behaves_like 'a parsed Haml document'

    it 'keeps entities, escaped text and trailing spaces out of scripts' do
      result = described_class.parse(haml)
      expect(result.errors).to be_empty
      expect(result.document.each_descendant(type: Hamli::ScriptNode).to_a).to be_empty
      expect(result.document.body.last.body.first.name).to eq('li')
    end
  end

  context 'with plain text' do
    let(:haml) do
      <<~HAML
        a
      HAML
    end

    let(:tree) do
      <<~TREE
        Document
          Text "a"
      TREE
    end

    it_behaves_like 'a parsed Haml document'
  end

  context 'with an explicit text marker' do
    let(:haml) do
      <<~HAML
        == a
      HAML
    end

    let(:tree) do
      <<~TREE
        Document
          Text "a"
      TREE
    end

    it_behaves_like 'a parsed Haml document'
  end

  context 'with incomplete interpolation' do
    let(:haml) do
      <<~'HAML'.chomp
        %p Hello #{name
      HAML
    end

    let(:tree) do
      <<~'TREE'
        Document
          Tag "p"
            InterpolatedText "Hello \#{name"
      TREE
    end

    let(:errors) do
      ['unclosed interpolation']
    end

    it_behaves_like 'a parsed Haml document'

    it 'reports incomplete interpolation in Haml text' do
      expect(described_class.parse(haml)).not_to be_success
    end
  end

  context 'with escaped delimiters after CRLF' do
    let(:haml) do
      "%div\r\n日本語\\\#{skip}\#{items.map { |x| x }}後"
    end

    let(:tree) do
      <<~'TREE'
        Document
          Tag "div"
          InterpolatedText "日本語\\\#{skip}\#{items.map { |x| x }}後"
            Interpolation "\#{items.map { |x| x }}"
      TREE
    end

    it_behaves_like 'a parsed Haml document'

    it 'skips escaped interpolation and locates a nested block after CRLF' do
      expressions = described_class.parse(haml).document.each_descendant(type: Hamli::InterpolationNode).to_a
      expect(expressions.map(&:slice)).to eq(['#{items.map { |x| x }}'])
      expect(expressions.first.location.start_byte_offset).to eq(haml.byteindex('#{items'))
      expect(expressions.first.location.start_character_offset).to eq(haml.index('#{items'))
    end
  end

  context 'with nested braces' do
    let(:haml) do
      <<~'HAML'.chomp
        日本語 #{{a: 1}}
      HAML
    end

    let(:tree) do
      <<~'TREE'
        Document
          InterpolatedText "日本語 \#{{a: 1}}"
            Interpolation "\#{{a: 1}}"
      TREE
    end

    it_behaves_like 'a parsed Haml document'

    it 'keeps the inner braces of an interpolated hash after multibyte text' do
      expression = described_class.parse(haml).document.each_descendant(type: Hamli::InterpolationNode).first
      expect(expression.content_location.slice).to eq('{a: 1}')
      expect(expression.content_location.start_byte_offset).to eq(haml.byteindex('{a:'))
    end
  end

  context 'with a - marker before interpolation' do
    let(:haml) do
      "- foo do\n  \#{a}"
    end

    it 'finds interpolations inside - blocks' do
      result = described_class.parse(haml)
      expect(result.document.each_descendant(type: Hamli::InterpolationNode).map(&:slice)).to eq(['#{a}'])
    end
  end

  context 'with a = marker before interpolation' do
    let(:haml) do
      "= foo do\n  \#{a}"
    end

    it 'finds interpolations inside = blocks' do
      result = described_class.parse(haml)
      expect(result.document.each_descendant(type: Hamli::InterpolationNode).map(&:slice)).to eq(['#{a}'])
    end
  end

  context 'with nested Ruby inside multibyte text' do
    let(:haml) do
      <<~'HAML'.chomp
        %p 名 #{items.map { |item| item.name }} \#{ignored} #{user["}"]}
      HAML
    end

    let(:tree) do
      <<~'TREE'
        Document
          Tag "p"
            InterpolatedText "名 \#{items.map { |item| item.name }} \\\#{ignored} \#{user[\"}\"]}"
              Interpolation "\#{items.map { |item| item.name }}"
              Interpolation "\#{user[\"}\"]}"
      TREE
    end

    it_behaves_like 'a parsed Haml document'

    it 'finds nested Ruby and skips escaped delimiters in multibyte text' do
      parts = described_class.parse(haml).document.each_descendant(type: Hamli::InterpolationNode)
      expect(parts.map { |part| part.content_location.slice }).to eq(['items.map { |item| item.name }', 'user["}"]'])
    end
  end

  context 'with a variable in "#@foo"' do
    let(:haml) do
      "\#@foo"
    end

    let(:slices) do
      ["\#@foo"]
    end

    it_behaves_like 'interpolated text'
  end

  context 'with a variable in "#@foo.bar"' do
    let(:haml) do
      "\#@foo.bar"
    end

    let(:slices) do
      ["\#@foo"]
    end

    it_behaves_like 'interpolated text'
  end

  context 'with a variable in "#@foo{a: 1}"' do
    let(:haml) do
      "\#@foo{a: 1}"
    end

    let(:slices) do
      ["\#@foo"]
    end

    it_behaves_like 'interpolated text'
  end

  context 'with a variable in "%p #@foo"' do
    let(:haml) do
      "%p \#@foo"
    end

    let(:slices) do
      ["\#@foo"]
    end

    it_behaves_like 'interpolated text'
  end

  context 'with a variable in "%p #$PROGRAM_NAME"' do
    let(:haml) do
      "%p \#$PROGRAM_NAME"
    end

    let(:slices) do
      ["\#$PROGRAM_NAME"]
    end

    it_behaves_like 'interpolated text'
  end

  context 'with a variable in "%p #$0 #$1"' do
    let(:haml) do
      "%p \#$0 \#$1"
    end

    let(:slices) do
      ["\#$0", "\#$1"]
    end

    it_behaves_like 'interpolated text'
  end

  context 'with a variable in "%p 日本#@foo語#{1 + 1}#$PROGRAM_NAME"' do
    let(:haml) do
      "%p 日本\#@foo語\#{1 + 1}\#$PROGRAM_NAME"
    end

    let(:slices) do
      ["\#@foo", "\#{1 + 1}", "\#$PROGRAM_NAME"]
    end

    it_behaves_like 'interpolated text'
  end

  context 'with a variable in "%p!#@foo"' do
    let(:haml) do
      "%p!\#@foo"
    end

    let(:slices) do
      ["\#@foo"]
    end

    it_behaves_like 'interpolated text'
  end

  context 'with a variable in "%p{a: 1}#@foo"' do
    let(:haml) do
      "%p{a: 1}\#@foo"
    end

    let(:slices) do
      ["\#@foo"]
    end

    it_behaves_like 'interpolated text'
  end

  context 'with a variable in "%p<#@foo"' do
    let(:haml) do
      "%p<\#@foo"
    end

    let(:slices) do
      ["\#@foo"]
    end

    it_behaves_like 'interpolated text'
  end

  context 'with a variable in "== #@foo"' do
    let(:haml) do
      "== \#@foo"
    end

    let(:slices) do
      ["\#@foo"]
    end

    it_behaves_like 'interpolated text'
  end

  context 'with a variable in "! #@foo"' do
    let(:haml) do
      "! \#@foo"
    end

    let(:slices) do
      ["\#@foo"]
    end

    it_behaves_like 'interpolated text'
  end

  context 'with a variable in "!#@foo"' do
    let(:haml) do
      "!\#@foo"
    end

    let(:slices) do
      ["\#@foo"]
    end

    it_behaves_like 'interpolated text'
  end

  context 'with a variable in "\\\\#@foo"' do
    let(:haml) do
      "\\\#@foo"
    end

    let(:slices) do
      ["\#@foo"]
    end

    it_behaves_like 'interpolated text'
  end

  context 'with a variable in "a #@foo |\\n b |"' do
    let(:haml) do
      "a \#@foo |\n  b |"
    end

    let(:slices) do
      ["\#@foo"]
    end

    it_behaves_like 'interpolated text'
  end

  context 'with a variable in "%p\\r\\n #@foo\\r\\n%b c"' do
    let(:haml) do
      "%p\r\n  \#@foo\r\n%b c"
    end

    let(:slices) do
      ["\#@foo"]
    end

    it_behaves_like 'interpolated text'
  end

  context 'with a variable in "/ #@foo"' do
    let(:haml) do
      "/ \#@foo"
    end

    let(:slices) do
      ["\#@foo"]
    end

    it_behaves_like 'interpolated text'
  end

  context 'with a variable in "%p{a: 1}##@foo"' do
    let(:haml) do
      "%p{a: 1}#\#@foo"
    end

    let(:slices) do
      ["\#@foo"]
    end

    it_behaves_like 'interpolated text'
  end

  context 'with a variable in "%p{a: 1}#{1 + 1}"' do
    let(:haml) do
      "%p{a: 1}\#{1 + 1}"
    end

    let(:slices) do
      ["\#{1 + 1}"]
    end

    it_behaves_like 'interpolated text'
  end

  context 'with a variable in "%p(a)#{1 + 1}"' do
    let(:haml) do
      "%p(a)\#{1 + 1}"
    end

    let(:slices) do
      ["\#{1 + 1}"]
    end

    it_behaves_like 'interpolated text'
  end

  context 'with a variable in "%p<#{1 + 1}"' do
    let(:haml) do
      "%p<\#{1 + 1}"
    end

    let(:slices) do
      ["\#{1 + 1}"]
    end

    it_behaves_like 'interpolated text'
  end

  context 'with a variable in ".a>#{1 + 1}"' do
    let(:haml) do
      ".a>\#{1 + 1}"
    end

    let(:slices) do
      ["\#{1 + 1}"]
    end

    it_behaves_like 'interpolated text'
  end

  context 'with a variable in ":cdata\\n #@foo"' do
    let(:haml) do
      ":cdata\n  \#@foo"
    end

    let(:slices) do
      ["\#@foo"]
    end

    it_behaves_like 'interpolated text'
  end

  context 'with a variable in ":coffee\\n a = \'#@foo\'"' do
    let(:haml) do
      ":coffee\n  a = '\#@foo'"
    end

    let(:slices) do
      ["\#@foo"]
    end

    it_behaves_like 'interpolated text'
  end

  context 'with a variable in ":css\\n #@foo"' do
    let(:haml) do
      ":css\n  \#@foo"
    end

    let(:slices) do
      ["\#@foo"]
    end

    it_behaves_like 'interpolated text'
  end

  context 'with a variable in ":escaped\\n #@foo"' do
    let(:haml) do
      ":escaped\n  \#@foo"
    end

    let(:slices) do
      ["\#@foo"]
    end

    it_behaves_like 'interpolated text'
  end

  context 'with a variable in ":javascript\\n #@foo"' do
    let(:haml) do
      ":javascript\n  \#@foo"
    end

    let(:slices) do
      ["\#@foo"]
    end

    it_behaves_like 'interpolated text'
  end

  context 'with a variable in ":plain\\n #@foo"' do
    let(:haml) do
      ":plain\n  \#@foo"
    end

    let(:slices) do
      ["\#@foo"]
    end

    it_behaves_like 'interpolated text'
  end

  context 'with a variable in ":preserve\\n #@foo"' do
    let(:haml) do
      ":preserve\n  \#@foo"
    end

    let(:slices) do
      ["\#@foo"]
    end

    it_behaves_like 'interpolated text'
  end

  context 'without an interpolation in "a \\\\#@foo"' do
    let(:haml) do
      "a \\\#@foo"
    end

    it 'has no interpolation node' do
      expect(interpolations).to be_empty
    end
  end

  context 'without an interpolation in "a \\\\#$PROGRAM_NAME"' do
    let(:haml) do
      "a \\\#$PROGRAM_NAME"
    end

    it 'has no interpolation node' do
      expect(interpolations).to be_empty
    end
  end

  context 'without an interpolation in "a \\\\#@@foo"' do
    let(:haml) do
      "a \\\#@@foo"
    end

    it 'has no interpolation node' do
      expect(interpolations).to be_empty
    end
  end

  context 'without an interpolation in "%div#@foo"' do
    let(:haml) do
      "%div\#@foo"
    end

    it 'has no interpolation node' do
      expect(interpolations).to be_empty
    end
  end

  context 'without an interpolation in "%div#@foo.bar text"' do
    let(:haml) do
      "%div\#@foo.bar text"
    end

    it 'has no interpolation node' do
      expect(interpolations).to be_empty
    end
  end

  context 'without an interpolation in ".a#@foo"' do
    let(:haml) do
      ".a\#@foo"
    end

    it 'has no interpolation node' do
      expect(interpolations).to be_empty
    end
  end

  context 'without an interpolation in "%p(title=\\"#@foo\\")"' do
    let(:haml) do
      "%p(title=\"\#@foo\")"
    end

    it 'has no interpolation node' do
      expect(interpolations).to be_empty
    end
  end

  context 'without an interpolation in "%p(title=\\"#$PROGRAM_NAME\\")"' do
    let(:haml) do
      "%p(title=\"\#$PROGRAM_NAME\")"
    end

    it 'has no interpolation node' do
      expect(interpolations).to be_empty
    end
  end

  context 'without an interpolation in "%p(title=\\"\\\\#@foo\\")"' do
    let(:haml) do
      "%p(title=\"\\\#@foo\")"
    end

    it 'has no interpolation node' do
      expect(interpolations).to be_empty
    end
  end

  context 'without an interpolation in "%p(title=\'#@foo\')"' do
    let(:haml) do
      "%p(title='\#@foo')"
    end

    it 'has no interpolation node' do
      expect(interpolations).to be_empty
    end
  end

  context 'without an interpolation in "%p(title=\'\\\\#@foo\')"' do
    let(:haml) do
      "%p(title='\\\#@foo')"
    end

    it 'has no interpolation node' do
      expect(interpolations).to be_empty
    end
  end

  context 'without an interpolation in "/ \\\\#@foo"' do
    let(:haml) do
      "/ \\\#@foo"
    end

    it 'has no interpolation node' do
      expect(interpolations).to be_empty
    end
  end

  context 'without an interpolation in ":erb\\n #@foo"' do
    let(:haml) do
      ":erb\n  \#@foo"
    end

    it 'has no interpolation node' do
      expect(interpolations).to be_empty
    end
  end

  context 'without an interpolation in ":escaped\\n \\\\#@foo"' do
    let(:haml) do
      ":escaped\n  \\\#@foo"
    end

    it 'has no interpolation node' do
      expect(interpolations).to be_empty
    end
  end

  context 'without an interpolation in ":javascript\\n \\\\#@foo"' do
    let(:haml) do
      ":javascript\n  \\\#@foo"
    end

    it 'has no interpolation node' do
      expect(interpolations).to be_empty
    end
  end

  context 'with interpolation followed by text' do
    let(:haml) do
      <<~'HAML'
        #{a} b
      HAML
    end

    let(:tree) do
      <<~'TREE'
        Document
          InterpolatedText "\#{a} b"
            Interpolation "\#{a}"
      TREE
    end

    it_behaves_like 'a parsed Haml document'
  end

  context 'with escaped interpolation' do
    let(:haml) do
      <<~'HAML'
        \#{a}
      HAML
    end

    let(:tree) do
      <<~'TREE'
        Document
          InterpolatedText "\#{a}"
            Interpolation "\#{a}"
      TREE
    end

    it_behaves_like 'a parsed Haml document'
  end

  context 'with inconsistent indentation' do
    let(:haml) do
      <<~HAML.chomp
        %p
          = x
         = y
      HAML
    end

    let(:tree) do
      <<~TREE
        Document
          Tag "p"
            Output "= x"
      TREE
    end

    let(:errors) do
      ['unexpected indentation']
    end

    it_behaves_like 'a parsed Haml document'

    it 'rejects inconsistent indentation' do
      expect(described_class.parse(haml)).not_to be_success
    end
  end

  context 'with a partial dedent' do
    let(:haml) do
      <<~HAML
        %p
            a
          b
      HAML
    end

    let(:tree) do
      <<~TREE
        Document
          Tag "p"
            Text "a"
      TREE
    end

    let(:errors) do
      ['unexpected indentation']
    end

    it_behaves_like 'a parsed Haml document'

    it 'points to the first non-space character after malformed indentation' do
      error = described_class.parse(haml).errors.first
      expect(error.location.start_line).to eq(3)
      expect(error.location.start_character_column).to eq(2)
    end
  end

  context 'with blank lines before a malformed tag' do
    let(:haml) do
      "\r\n  \r\n%a.link(\r\n%p= user.name\r\n"
    end

    let(:tree) do
      <<~TREE
        Document
          Tag "a"
            Class ".link"
          Tag "p"
            Output "= user.name"
      TREE
    end

    let(:errors) do
      ['invalid attribute list']
    end

    it_behaves_like 'a parsed Haml document'

    it 'keeps the whole source and the successfully parsed attributes' do
      expect(result.document.slice).to eq(haml)
      expect(result.document.body.first.attributes.map(&:slice)).to eq(['.link'])
      expect(result.errors.map(&:message)).to eq(['invalid attribute list'])
    end

    it 'resumes at the next tag without losing its output expression' do
      expect(result.document.body.map(&:name)).to eq(%w[a p])
      expect(result.document.body.last.body.first.ruby_source).to eq('user.name')
    end
  end

  context 'with an inline output block' do
    let(:haml) do
      <<~HAML
        %article
          %section= items.each do |item|
            %p= item
          %aside
        %footer
      HAML
    end

    let(:tree) do
      <<~TREE
        Document
          Tag "article"
            Tag "section"
              Output "= items.each do |item|"
                Tag "p"
                  Output "= item"
            Tag "aside"
          Tag "footer"
      TREE
    end

    it_behaves_like 'a parsed Haml document'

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
    let(:haml) do
      <<~HAML
        %article
          %header
              %invalid
            %orphan
          %aside
        %footer
      HAML
    end

    let(:tree) do
      <<~TREE
        Document
          Tag "article"
            Tag "header"
            Tag "aside"
          Tag "footer"
      TREE
    end

    let(:errors) do
      ['unexpected indentation', 'unexpected indentation']
    end

    it_behaves_like 'a parsed Haml document'

    it 'recovers without attaching later lines to the wrong sibling' do
      expect(result.errors.map { |error| error.location.start_line }).to eq([3, 4])
      expect(result.document.body.map(&:name)).to eq(%w[article footer])
      expect(result.document.body.first.body.map(&:name)).to eq(%w[header aside])
    end
  end

  context 'with illegal children before a sibling' do
    let(:haml) do
      <<~HAML.chomp
        %p= 1
          %b hi
          %i bye
        %hr
      HAML
    end

    let(:tree) do
      <<~TREE
        Document
          Tag "p"
            Output "= 1"
              Tag "b"
                Text "hi"
              Tag "i"
                Text "bye"
          Tag "hr"
      TREE
    end

    let(:errors) do
      ['cannot nest content under an output expression']
    end

    it_behaves_like 'a parsed Haml document'

    it 'reports invalid nesting once and keeps parsing siblings' do
      result = described_class.parse(haml)

      expect(result.errors.size).to eq(1)
      expect(result.errors.first.location.slice).to eq('1')
      expect(result.document.body.last.name).to eq('hr')
    end
  end

  context 'with do inside a string' do
    let(:haml) do
      <<~HAML.chomp
        = 'do'
          child
      HAML
    end

    let(:tree) do
      <<~TREE
        Document
          Output "= 'do'"
            Text "child"
      TREE
    end

    let(:errors) do
      ['cannot nest content under an output expression']
    end

    it_behaves_like 'a parsed Haml document'

    it 'rejects nesting even when a complete expression contains the word do' do
      expect(described_class.parse(haml)).not_to be_success
    end
  end

  context 'with "%div\\n \\t%p" before a sibling' do
    let(:haml) do
      "%div\n \t%p\n%p=name"
    end

    it 'reports an error for "%div\\n \\t%p"' do
      result = described_class.parse(haml)
      expect(result.errors).not_to be_empty
    end
  end

  context 'with "%div\\n\\t%p\\n %p" before a sibling' do
    let(:haml) do
      "%div\n\t%p\n %p\n%p=name"
    end

    it 'reports an error for "%div\\n\\t%p\\n %p"' do
      result = described_class.parse(haml)
      expect(result.errors).not_to be_empty
    end
  end

  context 'with a dangling comma' do
    let(:haml) do
      <<~HAML
        =foo,
      HAML
    end

    let(:tree) do
      <<~TREE
        Document
          Output "= foo,"
      TREE
    end

    let(:errors) do
      ['expected Ruby continuation']
    end

    it_behaves_like 'a parsed Haml document'
  end

  context 'with a tab after -' do
    let(:haml) do
      "-\t|\n  value |\n%footer"
    end

    it 'joins a pipe continuation separated from - by a tab' do
      result = described_class.parse(haml)
      script, sibling = result.document.body

      expect(result.errors).to be_empty
      expect(script.ruby_source).to eq('value')
      expect(sibling.name).to eq('footer')
    end
  end

  context 'with a tab after =' do
    let(:haml) do
      "=\t|\n  value |\n%footer"
    end

    it 'joins a pipe continuation separated from = by a tab' do
      result = described_class.parse(haml)
      script, sibling = result.document.body

      expect(result.errors).to be_empty
      expect(script.ruby_source).to eq('value')
      expect(sibling.name).to eq('footer')
    end
  end

  context 'with pipes followed by commas' do
    let(:haml) do
      <<~HAML.chomp
        = helper( |
          one, |
          two,
          three)
        %p done
      HAML
    end

    let(:tree) do
      <<~TREE
        Document
          Output "= helper( one, two, three)"
          Tag "p"
            Text "done"
      TREE
    end

    it_behaves_like 'a parsed Haml document'

    it 'switches from pipes to commas without consuming the next sibling' do
      result = described_class.parse(haml)
      expect(result.errors).to be_empty
      expect(result.document.body.first.ruby_source).to eq('helper( one, two, three)')
      expect(result.document.body.last.name).to eq('p')
    end
  end

  context 'with a sibling after mixed continuations' do
    let(:haml) do
      <<~HAML.chomp
        %p.link( |
          x=) |
        %footer
      HAML
    end

    let(:tree) do
      <<~TREE
        Document
          Tag "p"
            Class ".link"
          Tag "footer"
      TREE
    end

    let(:errors) do
      ['invalid attribute list', 'unexpected indentation']
    end

    it_behaves_like 'a parsed Haml document'

    it 'resumes at the next sibling after both attribute parses fail' do
      result = described_class.parse(haml)
      expect(result.errors.first.message).to eq('invalid attribute list')
      expect(result.document.body.map(&:slice)).to eq(['%p.link', '%footer'])
    end
  end

  context 'with a continued self-closing tag' do
    let(:haml) do
      <<~HAML.chomp
        %br{a: 1, |
          b: 2}/ |
        %q
      HAML
    end

    let(:tree) do
      <<~'TREE'
        Document
          Tag "br"
            HashAttributes "{a: 1, |\n  b: 2}"
          Tag "q"
      TREE
    end

    it_behaves_like 'a parsed Haml document'

    it 'separates the closing slash and its pipe' do
      result = described_class.parse(haml)

      expect(result.errors).to be_empty
      expect(result.document.body.first.self_closing_location).to have_attributes(slice: '/', start_line: 2, start_byte_column: 7)
    end
  end

  context 'with joined content after a slash' do
    let(:haml) do
      <<~HAML.chomp
        %br/ |
          x |
      HAML
    end

    let(:tree) do
      <<~TREE
        Document
          Tag "br"
      TREE
    end

    let(:errors) do
      ['self-closing tag cannot have content', 'unexpected indentation']
    end

    it_behaves_like 'a parsed Haml document'

    it 'rejects content joined to a self-closing tag' do
      expect(described_class.parse(haml).errors.first.message).to eq('self-closing tag cannot have content')
    end
  end

  context 'with an invalid continued attribute' do
    let(:haml) do
      <<~HAML.chomp
        %p(a='1' |
          ?) |
      HAML
    end

    let(:tree) do
      <<~TREE
        Document
          Tag "p"
      TREE
    end

    let(:errors) do
      ['invalid attribute list', 'unexpected indentation']
    end

    it_behaves_like 'a parsed Haml document'

    it 'locates an invalid attribute after a joined line' do
      error = described_class.parse(haml).errors.first

      expect(error.message).to eq('invalid attribute list')
      expect(error.location).to have_attributes(start_line: 2, start_byte_column: 2)
    end
  end

  context 'with LF line endings' do
    let(:haml) do
      lines = ['%p{a: "日", |', '  b: 2}(c="x |', '  y" |', '  )[record, |', '  :x] |', '  本文 |', '%q 後']
      lines.join("\n")
    end

    let(:body) do
      described_class.parse(haml).document.body
    end

    it 'keeps the original slices of joined attributes' do
      hash, html, reference = body.first.attributes

      expect(hash).to have_attributes(slice: "{a: \"日\", |\n  b: 2}", ruby_source: '{a: "日", b: 2}')
      expect(html.attributes.first.value.slice).to eq("\"x |\n  y\"")
      expect(reference.slice).to eq("[record, |\n  :x]")
    end

    it 'keeps the original positions of the tag, its text and the next sibling' do
      tag, sibling = body

      expect(tag.location).to have_attributes(start_line: 1, end_line: 5, end_byte_column: 5)
      expect(tag.body.first.location).to have_attributes(slice: "|\n  本文 |", start_line: 5, start_byte_column: 6)
      expect(sibling.location).to have_attributes(start_line: 7, start_byte_column: 0)
    end
  end

  context 'with CRLF line endings' do
    let(:haml) do
      lines = ['%p{a: "日", |', '  b: 2}(c="x |', '  y" |', '  )[record, |', '  :x] |', '  本文 |', '%q 後']
      lines.join("\r\n")
    end

    let(:body) do
      described_class.parse(haml).document.body
    end

    it 'keeps the original slices of joined attributes' do
      hash, html, reference = body.first.attributes

      expect(hash).to have_attributes(slice: "{a: \"日\", |\r\n  b: 2}", ruby_source: '{a: "日", b: 2}')
      expect(html.attributes.first.value.slice).to eq("\"x |\r\n  y\"")
      expect(reference.slice).to eq("[record, |\r\n  :x]")
    end

    it 'keeps the original positions of the tag, its text and the next sibling' do
      tag, sibling = body

      expect(tag.location).to have_attributes(start_line: 1, end_line: 5, end_byte_column: 5)
      expect(tag.body.first.location).to have_attributes(slice: "|\r\n  本文 |", start_line: 5, start_byte_column: 6)
      expect(sibling.location).to have_attributes(start_line: 7, start_byte_column: 0)
    end
  end

  context 'with pipe-continued attributes' do
    let(:haml) do
      <<~HAML.chomp
        %input{ |
          type: "checkbox" |
        } |
      HAML
    end

    let(:tree) do
      <<~'TREE'
        Document
          Tag "input"
            HashAttributes "{ |\n  type: \"checkbox\" |\n}"
      TREE
    end

    it_behaves_like 'a parsed Haml document'

    it 'keeps the original range of pipe-continued attributes' do
      attributes = described_class.parse(haml).document.body.first.attributes.first

      expect(attributes.slice).to eq("{ |\n  type: \"checkbox\" |\n}")
      expect(attributes.location).to have_attributes(start_byte_column: 6, end_line: 3, end_byte_column: 1)
    end
  end

  context 'with pipe-continued interpolation' do
    let(:haml) do
      <<~'HAML'.chomp
        x = #{ "a". |
          upcase } |
      HAML
    end

    let(:tree) do
      <<~'TREE'
        Document
          InterpolatedText "x = \#{ \"a\". |\n  upcase } |"
            Interpolation "\#{ \"a\". |\n  upcase }"
      TREE
    end

    it_behaves_like 'a parsed Haml document'

    it 'keeps the original range of a pipe-continued interpolation' do
      expression = described_class.parse(haml).document.body.first.body.first

      expect(expression.content_location.slice).to eq(" \"a\". |\n  upcase ")
      expect(expression.location).to have_attributes(start_byte_column: 4, end_line: 2, end_byte_column: 10)
    end
  end

  context 'with pipe-continued text' do
    let(:haml) do
      <<~'HAML'.chomp
        %p Hello |
          =name #{name} |
        %p=title
      HAML
    end

    let(:tree) do
      <<~'TREE'
        Document
          Tag "p"
            InterpolatedText "Hello |\n  =name \#{name} |"
              Interpolation "\#{name}"
          Tag "p"
            Output "= title"
      TREE
    end

    it_behaves_like 'a parsed Haml document'

    it 'keeps pipe-continued text together without treating it as another script' do
      result = described_class.parse(haml)
      expect(result.errors).to be_empty
      expect(result.document.each_descendant(type: Hamli::InterpolationNode).first.location.start_line).to eq(2)
      expect(result.document.each_descendant(type: Hamli::OutputNode).map(&:slice)).to eq(['title'])
    end
  end

  context 'with a template encoded as ISO-2022-JP' do
    let(:haml) do
      encode_template('ISO-2022-JP')
    end

    it 'returns a diagnostic for ISO-2022-JP' do
      result = described_class.parse(haml)
      expect(result).not_to be_success
      expect(result.document).to be_nil
      expect(result.errors.map(&:message)).to eq(['unsupported encoding ISO-2022-JP'])
    end
  end

  context 'with a template encoded as UTF-16' do
    let(:haml) do
      encode_template('UTF-16')
    end

    it 'returns a diagnostic for UTF-16' do
      result = described_class.parse(haml)
      expect(result).not_to be_success
      expect(result.document).to be_nil
      expect(result.errors.map(&:message)).to eq(['unsupported encoding UTF-16'])
    end
  end

  context 'with a template encoded as UTF-16BE' do
    let(:haml) do
      encode_template('UTF-16BE')
    end

    it 'returns a diagnostic for UTF-16BE' do
      result = described_class.parse(haml)
      expect(result).not_to be_success
      expect(result.document).to be_nil
      expect(result.errors.map(&:message)).to eq(['unsupported encoding UTF-16BE'])
    end
  end

  context 'with a template encoded as UTF-16LE' do
    let(:haml) do
      encode_template('UTF-16LE')
    end

    it 'returns a diagnostic for UTF-16LE' do
      result = described_class.parse(haml)
      expect(result).not_to be_success
      expect(result.document).to be_nil
      expect(result.errors.map(&:message)).to eq(['unsupported encoding UTF-16LE'])
    end
  end

  context 'with a template encoded as UTF-32' do
    let(:haml) do
      encode_template('UTF-32')
    end

    it 'returns a diagnostic for UTF-32' do
      result = described_class.parse(haml)
      expect(result).not_to be_success
      expect(result.document).to be_nil
      expect(result.errors.map(&:message)).to eq(['unsupported encoding UTF-32'])
    end
  end

  context 'with a template encoded as UTF-32BE' do
    let(:haml) do
      encode_template('UTF-32BE')
    end

    it 'returns a diagnostic for UTF-32BE' do
      result = described_class.parse(haml)
      expect(result).not_to be_success
      expect(result.document).to be_nil
      expect(result.errors.map(&:message)).to eq(['unsupported encoding UTF-32BE'])
    end
  end

  context 'with a template encoded as UTF-32LE' do
    let(:haml) do
      encode_template('UTF-32LE')
    end

    it 'returns a diagnostic for UTF-32LE' do
      result = described_class.parse(haml)
      expect(result).not_to be_success
      expect(result.document).to be_nil
      expect(result.errors.map(&:message)).to eq(['unsupported encoding UTF-32LE'])
    end
  end

  context 'with a template encoded as UTF-7' do
    let(:haml) do
      encode_template('UTF-7')
    end

    it 'returns a diagnostic for UTF-7' do
      result = described_class.parse(haml)
      expect(result).not_to be_success
      expect(result.document).to be_nil
      expect(result.errors.map(&:message)).to eq(['unsupported encoding UTF-7'])
    end
  end

  context 'with empty UTF-16LE input' do
    let(:haml) do
      ''.encode('UTF-16LE')
    end

    let(:errors) do
      ['unsupported encoding UTF-16LE']
    end

    it_behaves_like 'an invalid Haml document'
  end

  context 'with UTF-16LE input' do
    let(:haml) do
      "%p あ\n".encode('UTF-16LE')
    end

    it 'keeps the original input and encoding' do
      text = described_class.parse(haml).errors.first.location.source.text
      expect([text.b, text.encoding]).to eq([haml.b, Encoding::UTF_16LE])
    end
  end

  context 'with UTF-16BE input' do
    let(:haml) do
      <<~HAML.encode('UTF-16BE')
        %p a
        %p b
      HAML
    end

    it 'points the diagnostic at the start of the input' do
      location = described_class.parse(haml).errors.first.location
      expect([location.start_byte_offset, location.end_byte_offset]).to eq([0, 0])
      expect([location.start_line, location.start_character_column, location.start_character_offset]).to eq([1, 0, 0])
    end
  end

  context 'with an invalid UTF-16LE sequence' do
    let(:haml) do
      invalid_utf16le
    end

    it 'reports an invalid UTF-16 sequence as an unsupported encoding at the start' do
      error = described_class.parse(haml).errors.first
      expect(error.message).to eq('unsupported encoding UTF-16LE')
      expect([error.location.start_byte_offset, error.location.end_byte_offset]).to eq([0, 0])
      expect([error.location.start_character_offset, error.location.end_character_offset]).to eq([0, 0])
    end
  end

  context 'with invalid UTF-8 after a valid tag' do
    let(:haml) do
      "%p a\n%p \xFF".b.force_encoding('UTF-8')
    end

    it 'returns no document when the input contains an invalid byte sequence' do
      result = described_class.parse(haml)
      expect(result).not_to be_success
      expect(result.document).to be_nil
    end
  end

  context 'with invalid UTF-8 bytes' do
    let(:haml) do
      "%p \xFF\n".b.force_encoding('UTF-8')
    end

    it 'keeps reporting invalid characters in ASCII compatible encodings' do
      error = described_class.parse(haml).errors.first
      expect(error.message).to eq('invalid UTF-8 character')
      expect([error.location.start_byte_offset, error.location.end_byte_offset]).to eq([3, 4])
    end
  end

  context 'with a Windows-31J template' do
    let(:haml) do
      <<~HAML.encode('Windows-31J')
        %p 猫
      HAML
    end

    it 'keeps parsing ASCII compatible encodings other than UTF-8' do
      result = described_class.parse(haml)
      expect(result).to be_success
      expect(result.document.slice.encoding).to eq(Encoding::Windows_31J)
    end
  end

  context 'with an invalid byte after "猫\\n"' do
    let(:haml) do
      "猫\n\xFF"
    end

    it 'locates the first invalid UTF-8 byte after "猫\\n"' do
      span = described_class.parse(haml).errors.first.location
      expect([span.start_line, span.start_byte_column]).to eq([2, 0])
      expect([span.start_line, span.start_character_column]).to eq([2, 0])
      expect([span.start_byte_offset, span.start_character_offset]).to eq(["猫\n".bytesize, "猫\n".length])
      expect(span.slice.bytes).to eq([255])
    end
  end

  context 'with an invalid byte after "猫\\n猫"' do
    let(:haml) do
      "猫\n猫\xFF"
    end

    it 'locates the first invalid UTF-8 byte after "猫\\n猫"' do
      span = described_class.parse(haml).errors.first.location
      expect([span.start_line, span.start_byte_column]).to eq([2, 3])
      expect([span.start_line, span.start_character_column]).to eq([2, 1])
      expect([span.start_byte_offset, span.start_character_offset]).to eq(["猫\n猫".bytesize, "猫\n猫".length])
      expect(span.slice.bytes).to eq([255])
    end
  end

  context 'with an invalid byte after "猫\\r\\n😀猫"' do
    let(:haml) do
      "猫\r\n😀猫\xFF"
    end

    it 'locates the first invalid UTF-8 byte after "猫\\r\\n😀猫"' do
      span = described_class.parse(haml).errors.first.location
      expect([span.start_line, span.start_byte_column]).to eq([2, 7])
      expect([span.start_line, span.start_character_column]).to eq([2, 2])
      expect([span.start_byte_offset, span.start_character_offset]).to eq(["猫\r\n😀猫".bytesize, "猫\r\n😀猫".length])
      expect(span.slice.bytes).to eq([255])
    end
  end

  context 'with an invalid byte after "😀"' do
    let(:haml) do
      "😀\xFF"
    end

    it 'locates the first invalid UTF-8 byte after "😀"' do
      span = described_class.parse(haml).errors.first.location
      expect([span.start_line, span.start_byte_column]).to eq([1, 4])
      expect([span.start_line, span.start_character_column]).to eq([1, 1])
      expect([span.start_byte_offset, span.start_character_offset]).to eq(['😀'.bytesize, '😀'.length])
      expect(span.slice.bytes).to eq([255])
    end
  end

  context 'with a UTF-8 byte order mark' do
    let(:haml) do
      "\uFEFF%p 猫\n"
    end

    let(:tree) do
      <<~TREE
        Document
          Tag "p"
            Text "猫"
      TREE
    end

    it_behaves_like 'a parsed Haml document'

    it 'preserves the input including the byte order mark' do
      expect(described_class.parse(haml).document.slice).to eq(haml)
    end

    it 'keeps the original tag offsets' do
      tag = described_class.parse(haml).document.body.first
      expect(tag.slice).to eq('%p')
      expect(tag.location.start_byte_offset).to eq(3)
      expect(tag.location.start_character_offset).to eq(1)
    end

    it 'keeps the original text offsets' do
      tag = described_class.parse(haml).document.body.first
      expect(tag.body.first.location.start_byte_offset).to eq(6)
      expect(tag.body.first.location.start_character_offset).to eq(4)
    end

    it 'recognizes binary input and a mark without a template' do
      expect(described_class.parse("\uFEFF!!!".b).document.body.first).to be_a(Hamli::DoctypeNode)
      expect(described_class.parse("\uFEFF-# comment").document.body.first).to be_a(Hamli::HamlCommentNode)
      expect(described_class.parse("\uFEFF").document.body).to be_empty
    end

    it 'excludes the mark from filter indentation' do
      source = ":plain\n  \n  example\n"
      filter = described_class.parse("\uFEFF#{source}").document.body.first
      expect(filter.body_indentation).to eq(2)
      expect(filter.name_location.slice).to eq('plain')
      expect(described_class.compile("\uFEFF#{source}")).to eq(described_class.compile(source))
    end

    it 'ignores only one mark at the start of the file' do
      expect(described_class.parse("\n\uFEFF%p").document.body.first).to be_a(Hamli::TextNode)
      source = "\uFEFF\uFEFF%p"
      expect(described_class.parse(source).document.body.first).to be_a(Hamli::TextNode)
      expect(described_class.compile(source)).to include('%p')
    end
  end

  context 'with binary input with a byte order mark' do
    let(:haml) do
      "\xEF\xBB\xBF%p a\n".b
    end

    let(:tree) do
      <<~TREE
        Document
          Tag "p"
            Text "a"
      TREE
    end

    it_behaves_like 'a parsed Haml document'

    it 'keeps parsing binary input with a byte order mark' do
      result = described_class.parse(haml)
      expect(result).to be_success
      expect([result.document.slice.b, result.document.body.first.location.start_byte_offset]).to eq([haml, 3])
    end
  end

  context 'with "%p[items[0]"' do
    let(:haml) do
      '%p[items[0]'
    end

    let(:errors) do
      ['unclosed object reference']
    end

    it_behaves_like 'an invalid Haml document'
  end

  context 'with "%p{data: {a: 1}"' do
    let(:haml) do
      '%p{data: {a: 1}'
    end

    let(:errors) do
      ['unclosed attribute hash']
    end

    it_behaves_like 'an invalid Haml document'
  end

  context 'with "日本語#{items.map { |x| x }"' do
    let(:haml) do
      "日本語\#{items.map { |x| x }"
    end

    let(:errors) do
      ['unclosed interpolation']
    end

    it_behaves_like 'an invalid Haml document'
  end

  context 'with "%p[@user" before a sibling' do
    let(:haml) do
      "%p[@user\n%p=name"
    end

    it 'reports an error for "%p[@user"' do
      result = described_class.parse(haml)
      expect(result.errors).not_to be_empty
    end
  end

  context 'with "%p[a][b]" before a sibling' do
    let(:haml) do
      "%p[a][b]\n%p=name"
    end

    it 'reports an error for "%p[a][b]"' do
      result = described_class.parse(haml)
      expect(result.errors).not_to be_empty
    end
  end
end
