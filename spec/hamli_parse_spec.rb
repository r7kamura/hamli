# frozen_string_literal: true

require 'hamli'
require_relative 'support/parser_samples'
require_relative 'support/syntax_samples'
require_relative 'support/tree_dump'

RSpec.describe Hamli, '.parse' do
  include TreeDump

  describe 'document' do
    let(:text) do
      ParserSamples::JAPANESE.gsub("\n", "\r\n")
    end

    let(:result) do
      described_class.parse(text)
    end

    let(:article) do
      result.document.children.last.children.first
    end

    it 'returns an empty document for empty input' do
      expect(described_class.parse('').document.children).to be_empty
    end

    it 'retains nested tags and class shortcuts' do
      expect(result.errors).to be_empty
      expect(result.document.children.first.body.first.location.slice).to eq('投稿一覧')
      expect(article.name).to eq('article')
      expect(article.attributes.first.location.slice).to eq('.post')
    end

    it 'retains byte offsets across CRLF lines' do
      span = article.body.first.children.first.location
      expect(span.slice).to eq('post.title')
      expect(span.start_byte_offset).to eq(text.byteindex('post.title'))
      expect(span.start_line).to eq(4)
      expect(span.start_character_column).to eq(9)
    end

    it 'counts characters for columns and bytes for offsets' do
      location = described_class.parse(<<~HAML).document.children.first.body.first.location
        %p.abc= 名前
      HAML
      expect(location.slice).to eq('名前')
      expect(location.end_byte_offset - location.start_byte_offset).to eq(6)
      expect(Hamli::Location.new(location.source, 11, 14).start_character_column).to eq(9)
    end
  end

  describe 'tags' do
    it 'distinguishes explicit self-closing tags and records the slash separately' do
      explicit, implicit = described_class.parse("%hr.spacer/  \n%hr").document.body
      expect(explicit.slice).to eq('%hr.spacer/')
      expect(explicit.self_closing_location.slice).to eq('/')
      expect(explicit).to be_self_closing
      expect(implicit).not_to be_self_closing
    end

    it 'rejects content on self-closing tags and resumes at the next sibling' do
      result = described_class.parse(<<~HAML.chomp)
        %br/ text
        %hr/
          %p
        %footer
      HAML
      expect(result.errors.map { |error| error.location.slice.strip }).to eq(['text', '%p'])
      expect(result.document.body.map(&:name)).to eq(%w[br hr footer])
    end

    it 'reports only explicit whitespace controls' do
      nodes = described_class.parse(<<~HAML.chomp).document.body
        %pre
        %p<
        %p>
        %p<>
      HAML

      expect(nodes.map(&:inner_whitespace_control?)).to eq([false, true, false, true])
      expect(nodes.map(&:outer_whitespace_control?)).to eq([false, false, true, true])
    end

    describe 'ID shorthand' do
      ['#', '#!', '#?', '#あ', '# x'].each do |source|
        it "locates the missing ID in #{source.inspect}" do
          error = described_class.parse("日本語\r\n#{source}").errors.first

          expect(error.message).to eq('expected ID after #')
          expect(error.location).to have_attributes(slice: '#', start_line: 2, start_character_column: 0)
        end
      end

      ['#1', '#a-b', '#:x', '#{1}', '#@foo', '#$0', '\#', '%p #'].each do |source|
        it "accepts #{source.inspect}" do
          expect(described_class.parse(source).errors).to be_empty
        end
      end
    end

    it 'retains whitespace control between attributes and the output marker' do
      tag = described_class.parse('%span{ title: title }><= name').document.body.first
      expect(tag.whitespace_control_location.slice).to eq('><')
      expect(tag.body.first.slice).to eq('name')
    end

    it 'rejects interpolation in place of an id' do
      result = described_class.parse('%p#{x}')
      expect(result.errors.map(&:message)).to eq(['unsupported syntax'])
      expect(result.errors.first.location.slice).to eq('#{x}')
    end

    SyntaxSamples::ADJACENT_TEXT.each do |prefix, bodies|
      bodies.each do |body|
        context "with #{prefix}#{body}" do
          let(:source) do
            prefix + body
          end

          it 'starts the text immediately after the tag' do
            tag = described_class.parse(source).document.body.first
            expect(tag.slice).to eq(prefix)
            expect(tag.body.first).to be_a(Hamli::TextNode)
            expect(tag.body.first.location.start_byte_offset).to eq(prefix.bytesize)
            expect(tag.body.first.slice).to eq(body)
          end
        end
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

      it 'parses the tree' do
        result = described_class.parse(haml)
        expect(result.errors).to be_empty
        expect(dump_tree(result.document)).to eq(tree)
      end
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

      it 'parses the tree' do
        result = described_class.parse(haml)
        expect(result.errors).to be_empty
        expect(dump_tree(result.document)).to eq(tree)
      end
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

      it 'parses the tree' do
        result = described_class.parse(haml)
        expect(result.errors).to be_empty
        expect(dump_tree(result.document)).to eq(tree)
      end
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

      it 'parses the tree' do
        result = described_class.parse(haml)
        expect(result.errors).to be_empty
        expect(dump_tree(result.document)).to eq(tree)
      end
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

      it 'parses the tree' do
        result = described_class.parse(haml)
        expect(result.errors).to be_empty
        expect(dump_tree(result.document)).to eq(tree)
      end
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

      it 'parses the tree' do
        result = described_class.parse(haml)
        expect(result.errors).to be_empty
        expect(dump_tree(result.document)).to eq(tree)
      end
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

      it 'parses the tree' do
        result = described_class.parse(haml)
        expect(result.errors).to be_empty
        expect(dump_tree(result.document)).to eq(tree)
      end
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

      it 'parses the tree' do
        result = described_class.parse(haml)
        expect(result.errors).to be_empty
        expect(dump_tree(result.document)).to eq(tree)
      end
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

      it 'parses the tree' do
        result = described_class.parse(haml)
        expect(result.errors).to be_empty
        expect(dump_tree(result.document)).to eq(tree)
      end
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

      it 'parses the tree' do
        result = described_class.parse(haml)
        expect(result.errors).to be_empty
        expect(dump_tree(result.document)).to eq(tree)
      end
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

      it 'parses the tree' do
        result = described_class.parse(haml)
        expect(result.errors).to be_empty
        expect(dump_tree(result.document)).to eq(tree)
      end
    end
  end

  describe 'attributes' do
    it 'keeps nested object references and attribute hashes separate' do
      result = described_class.parse('%p[items[0]]{data: {a: "}"}} 日本語')
      expect(result.errors).to be_empty
      expect(result.document.each_descendant(type: Hamli::ObjectReferenceNode).map(&:slice)).to eq(['[items[0]]'])
      expect(result.document.each_descendant(type: Hamli::HashAttributesNode).map(&:slice)).to eq(['{data: {a: "}"}}'])
    end

    ['%a{ b: c', '%a[b', '%a(b', '%a(b="c', '%a(b=)'].each do |source|
      it "reports malformed attributes in #{source.inspect}" do
        expect(described_class.parse(source)).not_to be_success
      end
    end

    ['%p(', "%p(\n", "%p(title='日本語'\r\n  disabled\r\n"].each do |source|
      it "points to the opening parenthesis in #{source.inspect}" do
        error = described_class.parse("日本語\r\n#{source}").errors.first

        expect(error.message).to eq('unclosed attribute list')
        expect(error.location).to have_attributes(slice: '(', start_line: 2, start_character_column: 2)
      end
    end

    it 'reports incomplete attributes and continues on the following line' do
      partial = described_class.parse(<<~HAML.chomp)
        %p(title=
        = name
      HAML
      expect(partial).not_to be_success
      expect(partial.errors.first.location.start_line).to eq(1)
      expect(partial.document.children.last.location.slice).to eq('name')
    end

    it 'keeps a partial tag and resumes at its sibling' do
      result = described_class.parse(<<~HAML.chomp)
        %article.post
          %h2= post.title
          %p{
          %footer
            = post.author
      HAML
      expect(result.errors.map { |error| error.location.slice }).to eq(['{'])
      tags = result.document.body.first.body
      expect(tags.map(&:name)).to eq(%w[h2 p footer])
      expect(tags.last.body.first.slice).to eq('post.author')
    end

    it 'retains the full HTML attribute group without losing Ruby after it' do
      source = '%p(title="a) #{fn("x")}" disabled)= value'
      tag = described_class.parse(source).document.body.first
      expect(tag.attributes.first).to be_a(Hamli::HtmlAttributesNode)
      expect(tag.attributes.first.content_location.slice).to eq('title="a) #{fn("x")}" disabled')
      expect(tag.body.first.slice).to eq('value')
    end

    [['(disabled)', '{ title: title }'], ['{ title: title }', '(disabled)']].each do |groups|
      it "keeps mixed attributes in source order for #{groups.join}" do
        source = "%p.notice#{groups.join}>=title"
        result = described_class.parse(source)
        tag = result.document.body.first
        expect(tag.attributes.map(&:slice)).to eq(['.notice', *groups])
        expect(tag.whitespace_control_location.slice).to eq('>')
      end
    end

    it 'reports an error when the second attribute group is incomplete' do
      source = <<~HAML.chomp
        %p(disabled){ title: title
        %h2=title
      HAML
      expect(described_class.parse(source).errors).not_to be_empty
    end

    it 'reports an error for incomplete HTML attributes' do
      source = <<~HAML.chomp
        %p(title="broken)
        %h2=title
      HAML
      result = described_class.parse(source)
      expect(result.errors.size).to eq(1)
    end

    ['[user["]"]]', '[user["["]]', '[users[keys[0]], :row]'].each do |reference|
      context "with object reference #{reference}" do
        let(:result) do
          described_class.parse("%p#{reference} hi")
        end

        it 'locates the entire reference and its content' do
          node = result.document.body.first.attributes.first
          expect(result).to be_success
          expect(node).to be_a(Hamli::ObjectReferenceNode)
          expect(node.slice).to eq(reference)
          expect(node.content_location.slice).to eq(reference[1...-1])
        end

        it 'keeps the following text separate' do
          expect(result.document.body.first.body.first.slice).to eq('hi')
        end
      end
    end

    ['[user["]', '[user["]"]', '[users[0]'].each do |reference|
      context "with unclosed object reference #{reference}" do
        let(:result) do
          described_class.parse("%p#{reference}\n%em next")
        end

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
    end

    it 'rejects an incomplete expression inside a closed object reference' do
      result = described_class.parse('%p[user.fetch(] hi')
      expect(result.errors.map(&:message)).to eq(['invalid object reference'])
      expect(result.errors.first.location.slice).to eq('[user.fetch(]')
      expect(result.document.body.first.attributes).to be_empty
    end

    it 'retains expressions inside HTML attributes in source order' do
      source = '%a(href=@url title="名前 #{user["name"]} \#{literal}" disabled lang=language)'
      group = described_class.parse(source).document.body.first.attributes.first
      expect(group.each_descendant(type: Hamli::RubyExpressionNode).map { |node| node.content_location.slice }).to eq(['@url', 'user["name"]', 'language'])
    end

    it 'points to the missing value after a multiline attribute name' do
      result = described_class.parse(<<~HAML.chomp)
        %p(foo='bar'
          baz=)
      HAML

      expect(result.errors.first.location.start_line).to eq(2)
      expect(result.errors.first.location.start_character_column).to eq(6)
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

      it 'parses the tree' do
        result = described_class.parse(haml)
        expect(result.errors).to be_empty
        expect(dump_tree(result.document)).to eq(tree)
      end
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

      it 'parses the tree' do
        result = described_class.parse(haml)
        expect(result.errors).to be_empty
        expect(dump_tree(result.document)).to eq(tree)
      end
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

      it 'parses the tree' do
        result = described_class.parse(haml)
        expect(result.errors).to be_empty
        expect(dump_tree(result.document)).to eq(tree)
      end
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

      it 'parses the tree' do
        result = described_class.parse(haml)
        expect(result.errors).to be_empty
        expect(dump_tree(result.document)).to eq(tree)
      end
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

      it 'parses the tree' do
        result = described_class.parse(haml)
        expect(result.errors).to be_empty
        expect(dump_tree(result.document)).to eq(tree)
      end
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

      it 'parses the tree' do
        result = described_class.parse(haml)
        expect(result.errors).to be_empty
        expect(dump_tree(result.document)).to eq(tree)
      end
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

      it 'parses the tree' do
        result = described_class.parse(haml)
        expect(result.errors).to be_empty
        expect(dump_tree(result.document)).to eq(tree)
      end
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

      it 'parses the tree' do
        result = described_class.parse(haml)
        expect(result.errors).to be_empty
        expect(dump_tree(result.document)).to eq(tree)
      end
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

      it 'parses the tree' do
        result = described_class.parse(haml)
        expect(result.errors).to be_empty
        expect(dump_tree(result.document)).to eq(tree)
      end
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

      it 'parses the tree' do
        result = described_class.parse(haml)
        expect(result.errors).to be_empty
        expect(dump_tree(result.document)).to eq(tree)
      end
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

      it 'parses the tree' do
        result = described_class.parse(haml)
        expect(result.errors).to be_empty
        expect(dump_tree(result.document)).to eq(tree)
      end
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

      it 'parses the tree' do
        result = described_class.parse(haml)
        expect(result.errors).to be_empty
        expect(dump_tree(result.document)).to eq(tree)
      end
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

      it 'parses the tree' do
        result = described_class.parse(haml)
        expect(result.errors).to be_empty
        expect(dump_tree(result.document)).to eq(tree)
      end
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

      it 'parses the tree' do
        result = described_class.parse(haml)
        expect(result.errors).to be_empty
        expect(dump_tree(result.document)).to eq(tree)
      end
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

      it 'parses the tree' do
        result = described_class.parse(haml)
        expect(result.errors).to be_empty
        expect(dump_tree(result.document)).to eq(tree)
      end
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

      it 'parses the tree' do
        result = described_class.parse(haml)
        expect(result.errors).to be_empty
        expect(dump_tree(result.document)).to eq(tree)
      end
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

      it 'parses the tree' do
        result = described_class.parse(haml)
        expect(result.errors).to be_empty
        expect(dump_tree(result.document)).to eq(tree)
      end
    end
  end

  describe 'output' do
    it 'exposes script operators without changing the content span' do
      node = described_class.parse('%p!= name').document.body.first.body.first

      expect(node.operator).to eq('!=')
      expect(node.operator_location.slice).to eq('!=')
      expect(node.slice).to eq('name')
    end

    it 'points to the marker of a missing expression without consuming the next line' do
      result = described_class.parse("%p=  \r\n= title\r\n~")
      expect(result.errors.map { |error| error.location.slice }).to eq(%w[= ~])
      expect(result.document.each_descendant(type: Hamli::ScriptNode).map(&:slice)).to eq(['title'])
    end

    it 'allows Ruby percent literals and symbols after script markers' do
      tree = described_class.parse(<<~HAML.chomp).document
        - %i(one two).each do |item|
          = :symbol
      HAML
      expect(tree.each_descendant(type: Hamli::ScriptNode).map(&:slice)).to eq(['%i(one two).each do |item|', ':symbol'])
    end

    %w[!= &= ~ !~ &~].each do |marker|
      it "retains #{marker} as the output marker" do
        source = "%p#{marker}title"
        output = described_class.parse(source).document.body.first.body.first
        expect(output.operator_location.slice).to eq(marker)
        expect(output.slice).to eq('title')
      end
    end

    it 'accepts an output block with parameters' do
      expect(described_class.parse(<<~HAML.chomp)).to be_success
        = helper do |item|
          = item
      HAML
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

      it 'parses the tree' do
        result = described_class.parse(haml)
        expect(result.errors).to be_empty
        expect(dump_tree(result.document)).to eq(tree)
      end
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

      it 'parses the tree' do
        result = described_class.parse(haml)
        expect(result.errors).to be_empty
        expect(dump_tree(result.document)).to eq(tree)
      end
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

      it 'parses the tree' do
        result = described_class.parse(haml)
        expect(result.errors).to be_empty
        expect(dump_tree(result.document)).to eq(tree)
      end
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

      it 'parses the tree' do
        result = described_class.parse(haml)
        expect(result.errors).to be_empty
        expect(dump_tree(result.document)).to eq(tree)
      end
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

      it 'parses the tree' do
        result = described_class.parse(haml)
        expect(result.errors).to be_empty
        expect(dump_tree(result.document)).to eq(tree)
      end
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

      it 'parses the tree' do
        result = described_class.parse(haml)
        expect(result.errors).to be_empty
        expect(dump_tree(result.document)).to eq(tree)
      end
    end
  end

  describe 'control flow' do
    it 'locates an orphan else after a silent comment' do
      error = described_class.parse("%p\r\n  -# note\r\n  - else").errors.first

      expect(error.message).to eq('unexpected else')
      expect(error.location).to have_attributes(slice: 'else', start_line: 3, start_character_column: 4)
    end

    it 'reports an orphan else before errors in its children' do
      errors = described_class.parse(<<~HAML.chomp).errors
        - else
          - end
      HAML

      expect(errors.map(&:message)).to eq(['unexpected else', 'explicit end'])
    end

    it 'accepts an else across silent comments' do
      expect(described_class.parse("- if ok\r\n  日本語\r\n-# note\r\n- else\r\n  no").errors).to be_empty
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

      it 'parses the tree' do
        result = described_class.parse(haml)
        expect(result.errors).to be_empty
        expect(dump_tree(result.document)).to eq(tree)
      end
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

      it 'parses the tree' do
        result = described_class.parse(haml)
        expect(result.errors).to be_empty
        expect(dump_tree(result.document)).to eq(tree)
      end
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

      it 'parses the tree' do
        result = described_class.parse(haml)
        expect(result.errors).to be_empty
        expect(dump_tree(result.document)).to eq(tree)
      end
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

      it 'parses the tree' do
        result = described_class.parse(haml)
        expect(result.errors).to be_empty
        expect(dump_tree(result.document)).to eq(tree)
      end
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

      it 'parses the tree' do
        result = described_class.parse(haml)
        expect(result.errors).to be_empty
        expect(dump_tree(result.document)).to eq(tree)
      end
    end
  end

  describe 'HTML comments' do
    let(:result) do
      described_class.parse(<<~HAML)
        /
          %p hidden
        / inline
          %p invalid
        %footer
      HAML
    end

    it 'parses nested tags only when the comment has no inline text' do
      nested, inline, footer = result.document.body

      expect(nested.body.map(&:name)).to eq(['p'])
      expect(inline.body).to be_empty
      expect(result.errors.map(&:message)).to eq(['unexpected indentation'])
      expect(footer.name).to eq('footer')
    end

    it 'retains the original ranges of a continued comment and its interpolation' do
      source = "/ \u65e5 |\r\n  \#{name} |"
      comment, sibling = described_class.parse("%p before\r\n#{source}\r\n%p after").document.body.drop(1)
      expect(comment.slice).to eq(source)
      expect(comment.content.body.first.slice).to eq('#{name}')
      expect([comment, comment.content.body.first, sibling].map { |node| node.location.start_line }).to eq([2, 3, 4])
    end

    it 'retains the original ranges of a nested conditional comment and its interpolation' do
      source = "/[[日本 IE]] |\r\n  \#{name} |"
      comment, sibling = described_class.parse("%p before\r\n#{source}\r\n%p after").document.body.drop(1)
      expect([comment.slice, comment.condition, comment.content.body.first.slice]).to eq([source, '[[日本 IE]]', '#{name}'])
      expect([comment, comment.content.body.first, sibling].map { |node| node.location.start_line }).to eq([2, 3, 4])
      expect(comment.content.body.first.location.start_character_column).to eq(2)
    end

    it 'keeps the children of a nested conditional comment inside it' do
      comment, sibling = described_class.parse(<<~HAML.chomp).document.body
        /[[if IE]]
          %span hello
          world
        %p after
      HAML
      expect(comment.body.map { |node| node.location.start_line }).to eq([2, 3])
      expect(comment.body.first).to be_a(Hamli::TagNode)
      expect(comment.condition).to eq('[[if IE]]')
      expect(sibling.location.start_line).to eq(4)
    end

    it 'distinguishes HTML comments from silent comments' do
      tree = described_class.parse(<<~HAML.chomp).document
        /[if IE]
          %p= title
        -# hidden
          %p= ignored
      HAML
      expect(tree.body.map(&:class)).to eq([Hamli::HtmlCommentNode, Hamli::HamlCommentNode])
      expect(tree.each_descendant(type: Hamli::OutputNode).map(&:slice)).to eq(['title'])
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

      it 'parses the tree' do
        result = described_class.parse(haml)
        expect(result.errors).to be_empty
        expect(dump_tree(result.document)).to eq(tree)
      end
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

      it 'parses the tree' do
        result = described_class.parse(haml)
        expect(result.errors).to be_empty
        expect(dump_tree(result.document)).to eq(tree)
      end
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

      it 'parses the tree' do
        result = described_class.parse(haml)
        expect(result.errors).to be_empty
        expect(dump_tree(result.document)).to eq(tree)
      end
    end
  end

  describe 'Haml comments' do
    it 'retains the entire silent block including blank lines and resumes at a sibling' do
      comment = "-# hidden\r\n    %p{\r\n\r\n    = ignored"
      result = described_class.parse("%article\r\n  #{comment}\r\n  %p= title")
      expect(result.errors).to be_empty
      expect(result.document.body.first.body.map(&:slice)).to eq([comment, '%p'])
      expect(result.document.each_descendant(type: Hamli::ScriptNode).map(&:slice)).to eq(['title'])
    end

    it 'keeps inline and empty silent comments as leaves' do
      tree = described_class.parse(<<~HAML.chomp).document
        -# locals: (name:)
        -#
      HAML
      expect(tree.body.map(&:class)).to eq([Hamli::HamlCommentNode, Hamli::HamlCommentNode])
      expect(tree.body.map(&:slice)).to eq(['-# locals: (name:)', '-#'])
      expect(tree.body.first.children).to be_empty
    end

    it 'distinguishes Ruby comments from silent Haml comments' do
      source = <<~HAML.chomp
        - # rubocop:disable Style/StringLiterals
        -# hidden
      HAML
      result = described_class.parse(source)
      expect(result.errors).to be_empty
      expect(result.document.body.map(&:class)).to eq([Hamli::ControlNode, Hamli::HamlCommentNode])
      expect(result.document.body.first.ruby_source).to eq('# rubocop:disable Style/StringLiterals')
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

      it 'parses the tree' do
        result = described_class.parse(haml)
        expect(result.errors).to be_empty
        expect(dump_tree(result.document)).to eq(tree)
      end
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

      it 'parses the tree' do
        result = described_class.parse(haml)
        expect(result.errors).to be_empty
        expect(dump_tree(result.document)).to eq(tree)
      end
    end
  end

  describe 'filters' do
    it 'locates the original filter name after multibyte text' do
      node = described_class.parse("日本語\r\n:CSS\n  a {}").document.body.last

      expect(node.name).to eq('css')
      expect(node.name_location.slice).to eq('CSS')
      expect(node.name_location.start_line).to eq(2)
    end

    it 'allows mixed whitespace after the filter indentation' do
      expect(described_class.parse("%p\n  :plain\n    text\n    \tmore")).to be_success
    end

    it 'does not inspect the body of a filter' do
      source = ":css\r\n  .class {\r\n    =ignored\r\n  }\r\n%p=title"
      tree = described_class.parse(source).document
      expect(tree.body.first.name).to eq('css')
      expect(tree.body.first.slice).to end_with('  }')
      expect(tree.each_descendant(type: Hamli::OutputNode).map(&:slice)).to eq(['title'])
    end

    it 'finds Ruby inside a JavaScript filter without interpreting its body as tags' do
      source = ":javascript\n  %p=ignored\n  say(\"\#{user.name}\", \"\\\#{ignored}\")\n%p=title"
      tree = described_class.parse(source).document
      expect(tree.body.first.children.map(&:slice)).to eq(['#{user.name}'])
      expect(tree.body.first.children.first.location.start_line).to eq(3)
      expect(tree.each_descendant(type: Hamli::OutputNode).map(&:slice)).to eq(['title'])
    end

    it 'leaves Ruby string interpolation to the Ruby parser' do
      filter = described_class.parse(<<~'HAML'.chomp).document.body.first
        :ruby
          puts "#{user.name}"
      HAML
      expect(filter.children).to be_empty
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

      it 'parses the tree' do
        result = described_class.parse(haml)
        expect(result.errors).to be_empty
        expect(dump_tree(result.document)).to eq(tree)
      end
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

      it 'parses the tree' do
        result = described_class.parse(haml)
        expect(result.errors).to be_empty
        expect(dump_tree(result.document)).to eq(tree)
      end
    end
  end

  describe 'doctypes' do
    it 'preserves doctype spelling without swallowing other output syntax' do
      result = described_class.parse(<<~HAML.chomp)
        !!! XML
        !!! 5
        !=
      HAML
      expect(result.document.body.map(&:class)).to eq([Hamli::DoctypeNode, Hamli::DoctypeNode])
      expect(result.document.body.map(&:slice)).to eq(['!!! XML', '!!! 5'])
      expect(result.errors.map { |error| error.location.slice }).to eq(['!='])
    end

    it 'rejects children of a doctype' do
      expect(described_class.parse(<<~HAML.chomp)).not_to be_success
        !!!
          %p
      HAML
    end

    it 'keeps the original spelling of a normalized doctype' do
      node = described_class.parse("!!!  Strict  \r\n").document.body.first

      expect(node.type).to eq('strict')
      expect(node.type_location.slice).to eq('Strict')
      expect(node.type_location.start_character_column).to eq(5)
    end

    it 'leaves an omitted doctype unspecified' do
      node = described_class.parse('!!!').document.body.first

      expect(node.type).to be_nil
      expect(node.type_location).to be_nil
    end
  end

  describe 'text' do
    it 'keeps an equals sign after a space as text' do
      content = described_class.parse('%p = foo').document.children.first.body.first
      expect(content).to be_a(Hamli::TextNode)
      expect(content.location.slice).to eq('= foo')
    end

    it 'distinguishes the text operator from the interpolation content' do
      node = described_class.parse('%p&==  Hello #{name}').document.body.first.body.first

      expect(node.operator).to eq('&==')
      expect(node.operator_location.start_character_column).to eq(2)
      expect(node.slice).to eq('Hello #{name}')
    end

    it 'leaves ordinary interpolation without an operator' do
      node = described_class.parse('%p Hello #{name}').document.body.first.body.first

      expect(node.operator).to be_nil
      expect(node.operator_location).to be_nil
    end

    ['!', '!==', '&', '&==', '==', '\\'].each do |operator|
      it "exposes the #{operator} operator of plain text at the start of a line" do
        node = described_class.parse("日本語\n#{operator} Hello").document.body.last

        expect(node).to be_a(Hamli::TextNode)
        expect(node.operator).to eq(operator)
        expect(node.operator_location.start_character_offset).to eq(4)
        expect(node.operator_location.end_character_column).to eq(operator.length)
      end
    end

    ['!', '!==', '&', '&==', '=='].each do |operator|
      it "exposes the #{operator} operator of plain text after a tag" do
        node = described_class.parse("%p#{operator} Hello").document.body.first.body.first

        expect(node).to be_a(Hamli::TextNode)
        expect(node.operator).to eq(operator)
        expect(node.operator_location.start_character_column).to eq(2)
        expect(node.slice).to eq('Hello')
      end
    end

    it 'treats a backslash after a tag as text' do
      node = described_class.parse('%p\\= Hello').document.body.first.body.first

      expect(node.operator).to be_nil
      expect(node.slice).to eq('\\= Hello')
    end

    it 'leaves plain text without an operator' do
      nodes = described_class.parse(<<~HAML.chomp).document.each_descendant(type: Hamli::TextNode).to_a
        Hello
        %p Hello
        %p == Hello
      HAML

      expect(nodes.size).to eq(3)
      expect(nodes.map(&:operator)).to all(be_nil)
      expect(nodes.map(&:operator_location)).to all(be_nil)
    end

    it 'keeps entities, escaped text and trailing spaces out of scripts' do
      result = described_class.parse("&nbsp;\n\\- literal\n%ul  \n  %li Item")
      expect(result.errors).to be_empty
      expect(result.document.each_descendant(type: Hamli::ScriptNode).to_a).to be_empty
      expect(result.document.body.last.body.first.name).to eq('li')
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

      it 'parses the tree' do
        result = described_class.parse(haml)
        expect(result.errors).to be_empty
        expect(dump_tree(result.document)).to eq(tree)
      end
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

      it 'parses the tree' do
        result = described_class.parse(haml)
        expect(result.errors).to be_empty
        expect(dump_tree(result.document)).to eq(tree)
      end
    end
  end

  describe 'interpolation' do
    let(:interpolations) do
      described_class.parse(source).document.each_descendant(type: Hamli::InterpolationNode).to_a
    end

    it 'reports incomplete interpolation in Haml text' do
      expect(described_class.parse('%p Hello #{name')).not_to be_success
    end

    it 'skips escaped interpolation and locates a nested block after CRLF' do
      source = "%div\r\n日本語\\\#{skip}\#{items.map { |x| x }}後"
      expressions = described_class.parse(source).document.each_descendant(type: Hamli::InterpolationNode).to_a
      expect(expressions.map(&:slice)).to eq(['#{items.map { |x| x }}'])
      expect(expressions.first.location.start_byte_offset).to eq(source.byteindex('#{items'))
      expect(expressions.first.location.start_character_offset).to eq(source.index('#{items'))
    end

    it 'keeps the inner braces of an interpolated hash after multibyte text' do
      source = '日本語 #{{a: 1}}'
      expression = described_class.parse(source).document.each_descendant(type: Hamli::InterpolationNode).first
      expect(expression.content_location.slice).to eq('{a: 1}')
      expect(expression.content_location.start_byte_offset).to eq(source.byteindex('{a:'))
    end

    %w[- =].each do |marker|
      it "finds interpolations inside #{marker} blocks" do
        result = described_class.parse("#{marker} foo do\n  \#{a}")
        expect(result.document.each_descendant(type: Hamli::InterpolationNode).map(&:slice)).to eq(['#{a}'])
      end
    end

    it 'finds nested Ruby and skips escaped delimiters in multibyte text' do
      source = '%p 名 #{items.map { |item| item.name }} \#{ignored} #{user["}"]}'
      parts = described_class.parse(source).document.each_descendant(type: Hamli::InterpolationNode)
      expect(parts.map { |part| part.content_location.slice }).to eq(['items.map { |item| item.name }', 'user["}"]'])
    end

    SyntaxSamples::INTERPOLATIONS.each do |template, slices|
      context "with a variable in #{template.inspect}" do
        let(:source) do
          template
        end

        it 'locates each expression' do
          expect(interpolations.map(&:slice)).to eq(slices)
          expect(interpolations.map { |node| node.content_location.slice }).to eq(slices.map { |slice| slice.delete_prefix('#').delete_prefix('{').delete_suffix('}') })
        end
      end
    end

    SyntaxSamples::LITERAL_TEXT.each do |template|
      context "without an interpolation in #{template.inspect}" do
        let(:source) do
          template
        end

        it 'has no interpolation node' do
          expect(interpolations).to be_empty
        end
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

      it 'parses the tree' do
        result = described_class.parse(haml)
        expect(result.errors).to be_empty
        expect(dump_tree(result.document)).to eq(tree)
      end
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

      it 'parses the tree' do
        result = described_class.parse(haml)
        expect(result.errors).to be_empty
        expect(dump_tree(result.document)).to eq(tree)
      end
    end
  end

  describe 'indentation and nesting' do
    let(:result) do
      described_class.parse(source)
    end

    it 'rejects inconsistent indentation' do
      expect(described_class.parse(<<~HAML.chomp)).not_to be_success
        %p
          = x
         = y
      HAML
    end

    it 'points to the first non-space character after malformed indentation' do
      error = described_class.parse(<<~HAML).errors.first
        %p
            a
          b
      HAML
      expect(error.location.start_line).to eq(3)
      expect(error.location.start_character_column).to eq(2)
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

    it 'reports invalid nesting once and keeps parsing siblings' do
      source = <<~HAML.chomp
        %p= 1
          %b hi
          %i bye
        %hr
      HAML
      result = described_class.parse(source)

      expect(result.errors.size).to eq(1)
      expect(result.errors.first.location.slice).to eq('1')
      expect(result.document.body.last.name).to eq('hr')
    end

    it 'rejects nesting even when a complete expression contains the word do' do
      expect(described_class.parse(<<~HAML.chomp)).not_to be_success
        = 'do'
          child
      HAML
    end

    ["%div\n \t%p", "%div\n\t%p\n %p"].each do |invalid|
      it "reports an error for #{invalid.inspect}" do
        source = "#{invalid}\n%p=name"
        result = described_class.parse(source)
        expect(result.errors).not_to be_empty
      end
    end
  end

  describe 'line continuations' do
    it 'reports a dangling comma' do
      result = described_class.parse(<<~HAML)
        =foo,
      HAML
      expect(result.errors.map(&:message)).to eq(['expected Ruby continuation'])
    end

    ['-', '='].each do |operator|
      it "joins a pipe continuation separated from #{operator} by a tab" do
        result = described_class.parse("#{operator}\t|\n  value |\n%footer")
        script, sibling = result.document.body

        expect(result.errors).to be_empty
        expect(script.ruby_source).to eq('value')
        expect(sibling.name).to eq('footer')
      end
    end

    it 'switches from pipes to commas without consuming the next sibling' do
      result = described_class.parse(<<~HAML.chomp)
        = helper( |
          one, |
          two,
          three)
        %p done
      HAML
      expect(result.errors).to be_empty
      expect(result.document.body.first.ruby_source).to eq('helper( one, two, three)')
      expect(result.document.body.last.name).to eq('p')
    end

    it 'resumes at the next sibling after both attribute parses fail' do
      result = described_class.parse(<<~HAML.chomp)
        %p.link( |
          x=) |
        %footer
      HAML
      expect(result.errors.first.message).to eq('invalid attribute list')
      expect(result.document.body.map(&:slice)).to eq(['%p.link', '%footer'])
    end

    it 'separates the closing slash and its pipe' do
      result = described_class.parse(<<~HAML.chomp)
        %br{a: 1, |
          b: 2}/ |
        %q
      HAML

      expect(result.errors).to be_empty
      expect(result.document.body.first.self_closing_location).to have_attributes(slice: '/', start_line: 2, start_byte_column: 7)
    end

    it 'rejects content joined to a self-closing tag' do
      expect(described_class.parse(<<~HAML.chomp).errors.first.message).to eq('self-closing tag cannot have content')
        %br/ |
          x |
      HAML
    end

    it 'locates an invalid attribute after a joined line' do
      error = described_class.parse(<<~HAML.chomp).errors.first
        %p(a='1' |
          ?) |
      HAML

      expect(error.message).to eq('invalid attribute list')
      expect(error.location).to have_attributes(start_line: 2, start_byte_column: 2)
    end

    ["\n", "\r\n"].each do |newline|
      context "with #{newline.inspect} line endings" do
        let(:body) do
          lines = ['%p{a: "日", |', '  b: 2}(c="x |', '  y" |', '  )[record, |', '  :x] |', '  本文 |', '%q 後']
          described_class.parse(lines.join(newline)).document.body
        end

        it 'keeps the original slices of joined attributes' do
          hash, html, reference = body.first.attributes

          expect(hash).to have_attributes(slice: "{a: \"日\", |#{newline}  b: 2}", ruby_source: '{a: "日", b: 2}')
          expect(html.attributes.first.value.slice).to eq("\"x |#{newline}  y\"")
          expect(reference.slice).to eq("[record, |#{newline}  :x]")
        end

        it 'keeps the original positions of the tag, its text and the next sibling' do
          tag, sibling = body

          expect(tag.location).to have_attributes(start_line: 1, end_line: 5, end_byte_column: 5)
          expect(tag.body.first.location).to have_attributes(slice: "|#{newline}  本文 |", start_line: 5, start_byte_column: 6)
          expect(sibling.location).to have_attributes(start_line: 7, start_byte_column: 0)
        end
      end
    end

    it 'keeps the original range of pipe-continued attributes' do
      source = <<~HAML.chomp
        %input{ |
          type: "checkbox" |
        } |
      HAML
      attributes = described_class.parse(source).document.body.first.attributes.first

      expect(attributes.slice).to eq("{ |\n  type: \"checkbox\" |\n}")
      expect(attributes.location).to have_attributes(start_byte_column: 6, end_line: 3, end_byte_column: 1)
    end

    it 'keeps the original range of a pipe-continued interpolation' do
      source = <<~'HAML'.chomp
        x = #{ "a". |
          upcase } |
      HAML
      expression = described_class.parse(source).document.body.first.body.first

      expect(expression.content_location.slice).to eq(" \"a\". |\n  upcase ")
      expect(expression.location).to have_attributes(start_byte_column: 4, end_line: 2, end_byte_column: 10)
    end

    it 'keeps pipe-continued text together without treating it as another script' do
      source = <<~'HAML'.chomp
        %p Hello |
          =name #{name} |
        %p=title
      HAML
      result = described_class.parse(source)
      expect(result.errors).to be_empty
      expect(result.document.each_descendant(type: Hamli::InterpolationNode).first.location.start_line).to eq(2)
      expect(result.document.each_descendant(type: Hamli::OutputNode).map(&:slice)).to eq(['title'])
    end
  end

  describe 'encoding' do
    def encode_template(encoding, template = "%p a\n")
      template.encode(encoding)
    rescue Encoding::ConverterNotFoundError
      template.b.force_encoding(encoding)
    end

    def invalid_utf16le
      ("%p \n".encode('UTF-16LE').b + "\x00\xD8".b + "\n\x00".b).force_encoding('UTF-16LE')
    end

    %w[ISO-2022-JP UTF-16 UTF-16BE UTF-16LE UTF-32 UTF-32BE UTF-32LE UTF-7].each do |encoding|
      it "returns a diagnostic for #{encoding}" do
        result = described_class.parse(encode_template(encoding))
        expect(result).not_to be_success
        expect(result.document).to be_nil
        expect(result.errors.map(&:message)).to eq(["unsupported encoding #{encoding}"])
      end
    end

    it 'returns a diagnostic for an empty template in UTF-16LE' do
      result = described_class.parse(''.encode('UTF-16LE'))
      expect(result.errors.map(&:message)).to eq(['unsupported encoding UTF-16LE'])
    end

    it 'keeps the original input and encoding' do
      source = "%p あ\n".encode('UTF-16LE')
      text = described_class.parse(source).errors.first.location.source.text
      expect([text.b, text.encoding]).to eq([source.b, Encoding::UTF_16LE])
    end

    it 'points the diagnostic at the start of the input' do
      location = described_class.parse(<<~HAML.encode('UTF-16BE')).errors.first.location
        %p a
        %p b
      HAML
      expect([location.start_byte_offset, location.end_byte_offset]).to eq([0, 0])
      expect([location.start_line, location.start_character_column, location.start_character_offset]).to eq([1, 0, 0])
    end

    it 'reports an invalid UTF-16 sequence as an unsupported encoding at the start' do
      error = described_class.parse(invalid_utf16le).errors.first
      expect(error.message).to eq('unsupported encoding UTF-16LE')
      expect([error.location.start_byte_offset, error.location.end_byte_offset]).to eq([0, 0])
      expect([error.location.start_character_offset, error.location.end_character_offset]).to eq([0, 0])
    end

    it 'returns no document when the input contains an invalid byte sequence' do
      result = described_class.parse("%p a\n%p \xFF".b.force_encoding('UTF-8'))
      expect(result).not_to be_success
      expect(result.document).to be_nil
    end

    it 'keeps reporting invalid characters in ASCII compatible encodings' do
      error = described_class.parse("%p \xFF\n".b.force_encoding('UTF-8')).errors.first
      expect(error.message).to eq('invalid UTF-8 character')
      expect([error.location.start_byte_offset, error.location.end_byte_offset]).to eq([3, 4])
    end

    it 'keeps parsing ASCII compatible encodings other than UTF-8' do
      result = described_class.parse(<<~HAML.encode('Windows-31J'))
        %p 猫
      HAML
      expect(result).to be_success
      expect(result.document.slice.encoding).to eq(Encoding::Windows_31J)
    end

    {
      "猫\n" => [2, 0, 0],
      "猫\n猫" => [2, 3, 1],
      "猫\r\n😀猫" => [2, 7, 2],
      '😀' => [1, 4, 1]
    }.each do |prefix, (line, byte_column, character_column)|
      it "locates the first invalid UTF-8 byte after #{prefix.inspect}" do
        span = described_class.parse("#{prefix}\xFF").errors.first.location
        expect([span.start_line, span.start_byte_column]).to eq([line, byte_column])
        expect([span.start_line, span.start_character_column]).to eq([line, character_column])
        expect([span.start_byte_offset, span.start_character_offset]).to eq([prefix.bytesize, prefix.length])
        expect(span.slice.bytes).to eq([255])
      end
    end

    describe 'byte order marks' do
      let(:template) do
        "\uFEFF%p 猫\n"
      end

      it 'preserves the input including the byte order mark' do
        expect(described_class.parse(template).document.slice).to eq(template)
      end

      it 'keeps the original tag offsets' do
        tag = described_class.parse(template).document.body.first
        expect(tag.slice).to eq('%p')
        expect(tag.location.start_byte_offset).to eq(3)
        expect(tag.location.start_character_offset).to eq(1)
      end

      it 'keeps the original text offsets' do
        tag = described_class.parse(template).document.body.first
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

      it 'keeps parsing binary input with a byte order mark' do
        binary = "\xEF\xBB\xBF%p a\n".b
        result = described_class.parse(binary)
        expect(result).to be_success
        expect([result.document.slice.b, result.document.body.first.location.start_byte_offset]).to eq([binary, 3])
      end
    end
  end

  describe 'unclosed delimiters' do
    {
      '%p[items[0]' => 'unclosed object reference',
      '%p{data: {a: 1}' => 'unclosed attribute hash',
      '日本語#{items.map { |x| x }' => 'unclosed interpolation'
    }.each do |source, message|
      it "reports #{message} after a closed inner delimiter" do
        expect(described_class.parse(source).errors.map(&:message)).to eq([message])
      end
    end

    ['%p[@user', '%p[a][b]'].each do |invalid|
      it "reports an error for #{invalid.inspect}" do
        source = "#{invalid}\n%p=name"
        result = described_class.parse(source)
        expect(result.errors).not_to be_empty
      end
    end
  end
end
