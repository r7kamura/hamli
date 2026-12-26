# frozen_string_literal: true

module SyntaxSamples
  ADJACENT_TEXT = {
    '%p(a="1")' => ['#b', '(b="1")', '.b'],
    '%p<' => ['#b', '(b="1")', '.b', '{b: 1}'],
    '%p>' => ['#b', '(b="1")', '.b', '{b: 1}'],
    '%p[nil]' => ['#b', '.b'],
    '%p{a: 1}' => ['#b', '.b', '{b: 1}']
  }.freeze

  INTERPOLATIONS = {
    '#@foo' => ['#@foo'],
    '#@foo.bar' => ['#@foo'],
    '#@foo{a: 1}' => ['#@foo'],
    '%p #@foo' => ['#@foo'],
    '%p #$PROGRAM_NAME' => ['#$PROGRAM_NAME'],
    '%p #$0 #$1' => ['#$0', '#$1'],
    '%p 日本#@foo語#{1 + 1}#$PROGRAM_NAME' => ['#@foo', '#{1 + 1}', '#$PROGRAM_NAME'],
    '%p!#@foo' => ['#@foo'],
    '%p{a: 1}#@foo' => ['#@foo'],
    '%p<#@foo' => ['#@foo'],
    '== #@foo' => ['#@foo'],
    '! #@foo' => ['#@foo'],
    '!#@foo' => ['#@foo'],
    '\#@foo' => ['#@foo'],
    "a \#@foo |\n  b |" => ['#@foo'],
    "%p\r\n  \#@foo\r\n%b c" => ['#@foo'],
    '/ #@foo' => ['#@foo'],
    '%p{a: 1}##@foo' => ['#@foo'],
    '%p{a: 1}#{1 + 1}' => ['#{1 + 1}'],
    '%p(a)#{1 + 1}' => ['#{1 + 1}'],
    '%p<#{1 + 1}' => ['#{1 + 1}'],
    '.a>#{1 + 1}' => ['#{1 + 1}'],
    ":cdata\n  \#@foo" => ['#@foo'],
    ":coffee\n  a = '\#@foo'" => ['#@foo'],
    ":css\n  \#@foo" => ['#@foo'],
    ":escaped\n  \#@foo" => ['#@foo'],
    ":javascript\n  \#@foo" => ['#@foo'],
    ":plain\n  \#@foo" => ['#@foo'],
    ":preserve\n  \#@foo" => ['#@foo']
  }.freeze

  LITERAL_TEXT = [
    'a \#@foo',
    'a \#$PROGRAM_NAME',
    'a \#@@foo',
    '%div#@foo',
    '%div#@foo.bar text',
    '.a#@foo',
    '%p(title="#@foo")',
    '%p(title="#$PROGRAM_NAME")',
    '%p(title="\#@foo")',
    "%p(title='\#@foo')",
    "%p(title='\\\#@foo')",
    '/ \#@foo',
    ":erb\n  \#@foo",
    ":escaped\n  \\\#@foo",
    ":javascript\n  \\\#@foo"
  ].freeze
end
