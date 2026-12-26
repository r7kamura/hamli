# frozen_string_literal: true

require 'hamli'

RSpec.describe 'Hamli::Parser' do
  ['#', '#!', '#?', '#あ', '# x'].each do |source|
    it "locates the missing ID in #{source.inspect}" do
      error = Hamli.parse("日本語\r\n#{source}").errors.first

      expect(error.message).to eq('expected ID after #')
      expect(error.location).to have_attributes(slice: '#', start_line: 2, start_character_column: 0)
    end
  end

  ['#1', '#a-b', '#:x', '#{1}', '#@foo', '#$0', '\#', '%p #'].each do |source|
    it "accepts #{source.inspect}" do
      expect(Hamli.parse(source).errors).to be_empty
    end
  end

  ['%p(', "%p(\n", "%p(title='日本語'\r\n  disabled\r\n"].each do |source|
    it "points to the opening parenthesis in #{source.inspect}" do
      error = Hamli.parse("日本語\r\n#{source}").errors.first

      expect(error.message).to eq('unclosed attribute list')
      expect(error.location).to have_attributes(slice: '(', start_line: 2, start_character_column: 2)
    end
  end

  ['-', '='].each do |operator|
    it "joins a pipe continuation separated from #{operator} by a tab" do
      result = Hamli.parse("#{operator}\t|\n  value |\n%footer")
      script, sibling = result.document.body

      expect(result.errors).to be_empty
      expect(script.ruby_source).to eq('value')
      expect(sibling.name).to eq('footer')
    end
  end

  it 'locates an orphan else after a silent comment' do
    error = Hamli.parse("%p\r\n  -# note\r\n  - else").errors.first

    expect(error.message).to eq('unexpected else')
    expect(error.location).to have_attributes(slice: 'else', start_line: 3, start_character_column: 4)
  end

  it 'reports an orphan else before errors in its children' do
    errors = Hamli.parse("- else\n  - end").errors

    expect(errors.map(&:message)).to eq(['unexpected else', 'explicit end'])
  end

  it 'accepts an else across silent comments' do
    expect(Hamli.parse("- if ok\r\n  日本語\r\n-# note\r\n- else\r\n  no").errors).to be_empty
  end

  {
    '%div' => ['Tag'],
    '%div a b' => %w[Tag Text],
    "%div\n  %div" => %w[Tag Tag],
    'a' => ['Text'],
    '#{a} b' => %w[InterpolatedText Interpolation],
    '\#{a}' => %w[InterpolatedText Interpolation],
    '#a' => %w[Tag Id],
    '.a' => %w[Tag Class],
    '.a#b' => %w[Tag Class Id],
    '%div{ :a => b }' => %w[Tag HashAttributes],
    '%div{ :data => { a => b } }' => %w[Tag HashAttributes],
    "%div{ :a => b,\n      :c => d}" => %w[Tag HashAttributes],
    '%div(a)' => %w[Tag HtmlAttributes HtmlAttribute],
    '%div(a=b)' => %w[Tag HtmlAttributes HtmlAttribute RubyExpression],
    '%div(a=@@b)' => %w[Tag HtmlAttributes HtmlAttribute RubyExpression],
    '%div(a=@b)' => %w[Tag HtmlAttributes HtmlAttribute RubyExpression],
    '%div(a=$b)' => %w[Tag HtmlAttributes HtmlAttribute RubyExpression],
    '%div(key1=value1 key2=value2)' => %w[Tag HtmlAttributes HtmlAttribute RubyExpression HtmlAttribute RubyExpression],
    "%div(key1=value1\n     key2=value2)" => %w[Tag HtmlAttributes HtmlAttribute RubyExpression HtmlAttribute RubyExpression],
    '%div(a="b")' => %w[Tag HtmlAttributes HtmlAttribute String],
    '%div(@a.b="}")' => %w[Tag HtmlAttributes HtmlAttribute String],
    '%div[@user, :greeting]' => %w[Tag ObjectReference],
    '%div[user]{:class => \'alpha bravo\'}' => %w[Tag ObjectReference HashAttributes],
    '%div= a' => %w[Tag Output],
    "%p<>\n  = a" => %w[Tag Output],
    '%p /a' => %w[Tag Text],
    '/ a' => ['HtmlComment'],
    "/\n  %div a" => %w[HtmlComment Tag Text],
    "/[if IE]\n  %div a" => %w[HtmlComment Tag Text],
    ":javascript\n  a" => ['Filter'],
    ":javascript\n  \#{a(\n    b\n  )}" => %w[Filter Interpolation],
    '-# a' => ['HamlComment'],
    "-#\n  a\n    b" => ['HamlComment'],
    "%div\n  -# a" => %w[Tag HamlComment],
    '- a' => ['Control'],
    "- a |\n  b |" => ['Control'],
    "- a + |\n  b |\n= c" => %w[Control Output],
    '- a do |b|' => ['Control'],
    '= a' => ['Output'],
    "= a,\n    b" => ['Output'],
    "= a,\n\n  b" => ['Output'],
    '&= a' => ['Output'],
    '!= a' => ['Output'],
    '~ a' => ['Output'],
    '== a' => ['Text'],
    '%p&= a' => %w[Tag Output],
    '%p!= a' => %w[Tag Output],
    '%p== a' => %w[Tag Text],
    '%p = a' => %w[Tag Text],
    "- a do |b|\n  .row\n    .cell\n  .row\n    .cell" => %w[Control Tag Class Tag Class Tag Class Tag Class]
  }.each do |source, expected|
    it "parses #{source.inspect} in source order" do
      result = Hamli.parse("#{source}\n")
      expect(result.errors).to be_empty
      expect(result.document.each_descendant.map { |node| node.class.name.delete_prefix('Hamli::').delete_suffix('Node') }).to eq(expected)
    end
  end

  ['%a{ b: c', '%a[b', '%a(b', '%a(b="c', '%a(b=)'].each do |source|
    it "reports malformed attributes in #{source.inspect}" do
      expect(Hamli.parse(source)).not_to be_success
    end
  end

  {
    "猫\n" => [2, 0, 0],
    "猫\n猫" => [2, 3, 1],
    "猫\r\n😀猫" => [2, 7, 2],
    '😀' => [1, 4, 1]
  }.each do |prefix, (line, byte_column, character_column)|
    it "locates the first invalid UTF-8 byte after #{prefix.inspect}" do
      span = Hamli.parse("#{prefix}\xFF").errors.first.location
      expect([span.start_line, span.start_byte_column]).to eq([line, byte_column])
      expect([span.start_line, span.start_character_column]).to eq([line, character_column])
      expect([span.start_byte_offset, span.start_character_offset]).to eq([prefix.bytesize, prefix.length])
      expect(span.slice.bytes).to eq([255])
    end
  end

  it 'points to the first non-space character after malformed indentation' do
    error = Hamli.parse("%p\n    a\n  b\n").errors.first
    expect(error.location.start_line).to eq(3)
    expect(error.location.start_character_column).to eq(2)
  end

  it 'keeps nested object references and attribute hashes separate' do
    result = Hamli.parse('%p[items[0]]{data: {a: "}"}} 日本語')
    expect(result.errors).to be_empty
    expect(result.document.each_descendant(type: Hamli::ObjectReferenceNode).map(&:slice)).to eq(['[items[0]]'])
    expect(result.document.each_descendant(type: Hamli::HashAttributesNode).map(&:slice)).to eq(['{data: {a: "}"}}'])
  end

  it 'skips escaped interpolation and locates a nested block after CRLF' do
    source = "%div\r\n日本語\\\#{skip}\#{items.map { |x| x }}後"
    expressions = Hamli.parse(source).document.each_descendant(type: Hamli::InterpolationNode).to_a
    expect(expressions.map(&:slice)).to eq(['#{items.map { |x| x }}'])
    expect(expressions.first.location.start_byte_offset).to eq(source.byteindex('#{items'))
    expect(expressions.first.location.start_character_offset).to eq(source.index('#{items'))
  end

  {
    '%p[items[0]' => 'unclosed object reference',
    '%p{data: {a: 1}' => 'unclosed attribute hash',
    '日本語#{items.map { |x| x }' => 'unclosed interpolation'
  }.each do |source, message|
    it "reports #{message} after a closed inner delimiter" do
      expect(Hamli.parse(source).errors.map(&:message)).to eq([message])
    end
  end

  it 'keeps the inner braces of an interpolated hash after multibyte text' do
    source = '日本語 #{{a: 1}}'
    expression = Hamli.parse(source).document.each_descendant(type: Hamli::InterpolationNode).first
    expect(expression.content_location.slice).to eq('{a: 1}')
    expect(expression.content_location.start_byte_offset).to eq(source.byteindex('{a:'))
  end

  %w[- =].each do |marker|
    it "finds interpolations inside #{marker} blocks" do
      result = Hamli.parse("#{marker} foo do\n  \#{a}")
      expect(result.document.each_descendant(type: Hamli::InterpolationNode).map(&:slice)).to eq(['#{a}'])
    end
  end
end
