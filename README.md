# Hamli

A [Haml](https://github.com/haml/haml) parser with source locations for static analysis.

This README describes the upcoming parser API. For the released 0.8.0 API,
see the [0.8.0 documentation](https://github.com/r7kamura/hamli/tree/v0.8.0).

## Installation

Use Ruby 3.3 or later. To try this branch before release, add the following
line to your Gemfile and run `bundle install` in a separate project.

```ruby
gem 'hamli', github: 'r7kamura/hamli', branch: 'experimental-parser'
```

## Parsing a template

```ruby
require 'hamli'

source = "%article.post#intro\n  %h2= title\n"
result = Hamli.parse(source)

if result.success?
  document = result.value
  article = document.body.first
  p article.name # "article"
  p article.attributes.map(&:slice) # [".post", "#intro"]
  p article.body.map(&:slice) # ["%h2"]

  document.each_descendant(type: Hamli::OutputNode) do |output|
    p [output.ruby_source, output.location.start_line] # ["title", 2]
  end
else
  result.errors.each do |error|
    warn "#{error.location.start_line}:#{error.location.start_column} #{error.message}"
  end
end
```

`Hamli.parse` returns a `Hamli::Result`. Its `value` is a `Hamli::Document`,
even when errors leave the tree incomplete. Check `success?` before applying
edits. The result, its diagnostics and the entire tree are frozen. Editing
the original input string after parsing does not change the tree.
Hamli neither renders templates nor validates all Haml and Ruby syntax.

## Traversal

- `each_child` visits direct children. `children` returns them as an array.
- `each_descendant` visits all descendants, including those below nodes that
  do not match the optional `type:` filter.
- Both methods exclude the receiver, visit nodes in source order and return
  an enumerator when called without a block.
- A tag's children include its attributes followed by its body. Use `body`
  to visit only the content nested inside a tag.

## Source locations

`node.slice` returns the original text covered by `node.location`.
A tag covers its header. A script covers the Ruby after its marker.
Use `operator_location` for markers such as `!=`, `&=` and `~`.

- `start_offset` and `end_offset` are zero-based byte offsets. The end is
  exclusive. `length` is the number of bytes in the span.
  Use `source.byteslice(start_offset...end_offset)` for this range.
- `start_line` and `end_line` count from 1. `start_column` and `end_column`
  count characters from 0. The end position is immediately after the span.
  After a final newline it is column 0 of the next line. LF, CRLF and CR
  each count as a single line break.
- Locations refer to the original input, including CRLF. On script nodes,
  `ruby_source` joins continuation lines. Use the original locations when
  editing because offsets in joined Ruby may differ.

## Attributes and embedded Ruby

```ruby
require 'hamli'

tag = Hamli.parse('%a.button(href=url disabled)= label').value.body.first
p tag.each_child(type: Hamli::ClassNode).map(&:value) # ["button"]
group = tag.each_child(type: Hamli::HtmlAttributesNode).first
p group.attributes.map { |attribute| [attribute.name, attribute.value&.slice] }
# [["href", "url"], ["disabled", nil]]
```

- `ClassNode` and `IdNode` represent shorthand attributes.
- `HtmlAttributeNode` exposes `name`, `name_location`, `operator_location` and
  `value`. Boolean attributes have no operator or value. Duplicate attributes
  remain in source order.
- Values are `RubyExpressionNode`, `StringNode` or `InterpolatedStringNode`
  objects. Strings expose `opening_location`, `content_location` and
  `closing_location`.
- `InterpolationNode` is a subtype of `RubyExpressionNode`. It can occur in
  text, quoted attributes and filters such as JavaScript. Its
  `content_location` selects the Ruby inside the delimiters.
- `HashAttributesNode` and `ObjectReferenceNode` retain each group as one
  fragment. Use `content_location` to exclude the delimiters. Hamli uses Prism
  to locate Ruby boundaries without exposing a Ruby AST.
- Ruby, ERB and custom filters retain their source as opaque blocks.
  Silent Haml comments are opaque. HTML comments can contain Haml nodes.

## Migrating from 0.8

The parser API has changed. Consumers that depend on the old API, including
rubocop-haml 0.5.0, should stay on Hamli 0.8.x until they migrate.

- Replace `Hamli::Parser.new(file: path).call(source)` with `Hamli.parse(source)`.
  Keep the path alongside the result for diagnostics.
- Replace Temple array pattern matching with node traversal. Interpolations
  are part of the tree, so remove the separate `Hamli::Filters::Interpolation` pass.
- Replace rescues for Haml syntax errors with checks of `result.errors`.
  Diagnostic columns now start at zero.
- Convert byte offsets before passing them to APIs that expect character
  positions. This matters for non-ASCII templates.

## Experimental linter

```ruby
require 'hamli/linter'

report = Hamli::Linter.new.call('%p=title')
p report.findings.map(&:rule) # ["script-space-after"]
p report.corrected # "%p= title"
```

Any parse error disables all edits. Inspect `report.errors` for diagnostics.

## Development

Run `bundle exec rspec` and `bundle exec rubocop` to check changes.

Run `bundle exec ruby bin/compare path/to/haml-spec/tests.yml path/to/app/views`
to compare ordered output and control expressions with Haml. The comparison
does not check rendered HTML or every attribute. Batch timings include only
directory inputs with matching, nonempty expression lists.

Run `bundle exec ruby bin/benchmark` to compare parsing time, allocations and
approximate Ruby heap growth on ASCII and Japanese samples. See
[performance notes](PERFORMANCE.md) for measurements from earlier revisions.
