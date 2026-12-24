# Hamli

Yet another implementation for [Haml](https://github.com/haml/haml) template language.

Hamli is used by [Hamlcop](https://github.com/r7kamura/hamlcop).

This branch explores the next parser API. The grammar is incomplete and the return value of `Hamli::Parser#call` has changed. Use the main branch for the released API.

## Installation

Add this line to your application's Gemfile:

```ruby
gem 'hamli'
```

And then execute:

```
bundle install
```

Or install it yourself as:

```
gem install hamli
```

## Comparing parsers

Run `bundle exec rspec spec/hamli/parser_compatibility_spec.rb` to compare
control and output expressions with Haml. The tests also check that Hamli's
byte offsets select the original Ruby code.

Run `bundle exec ruby bin/benchmark` to compare elapsed time and allocated
objects per parse. Each sample repeats a six-line post list with an ASCII
or Japanese heading. The script reports medians over five rounds after
warmup, including parser construction. Compare results on the same machine
and Ruby version. These measurements exclude compilation and rendering.

### Experimental AST

Load the prototype explicitly with `require 'hamli'` and call
`Hamli.parse(text)`. Check `result.success?` before using `result.value`.
Errors include a location and leave a partial tree. The parser supports indentation,
shorthand tags, whitespace control, explicit self-closing tags, comments, doctypes,
filters and Ruby scripts. Scripts support comma and pipe continuations.
This is not a validator. A successful parse does not guarantee Haml compatibility.

- Output nodes retain the original marker (e.g. !=, &= or ~) in operator_location.
- InterpolatedTextNode retains the text and contains InterpolationNode children.
  Use content_location to select the Ruby inside each pair of interpolation delimiters.
- FilterNode retains the entire block. Built-in filters such as javascript and
  plain expose InterpolationNode children. Ruby, ERB and custom filters stay opaque.
  HamlCommentNode is opaque. HtmlCommentNode can have nested Haml children.
- Tag attributes can include shorthand nodes, an ObjectReferenceNode,
  a HashAttributesNode and an HtmlAttributesNode in source order. Each group
  spans its delimiters and content_location selects the interior.
- ClassNode and IdNode represent shorthand attributes such as .button and #home.
- HtmlAttributesNode exposes an ordered list of HtmlAttributeNode objects via
  attributes. Each attribute has a name, name_location, operator_location and
  value. Boolean attributes have no operator or value.
- Values are RubyExpressionNode, StringNode or InterpolatedStringNode objects.
  String locations include the quotes. Use opening_location, content_location
  and closing_location for the individual spans. InterpolationNode is a subtype
  of RubyExpressionNode. Use content_location for the embedded Ruby.
  Hash attributes remain a single Ruby fragment.
  Prism.lex locates Ruby boundaries without evaluating the expressions.

Locations refer to the original input, including CRLF. A tag spans its header
and an expression spans the Ruby after the marker. On script nodes, `slice`
preserves the original source including indentation, line breaks and continuation
markers. `ruby_source` joins lines for comparison with Haml. Use the original
source locations for edits since offsets in joined Ruby may differ. Byte offsets are zero-based
and end-exclusive. Lines start at 1 and character columns at 0.

`node.slice` returns the original text covered by its location. A tag exposes
`attributes` and `body` separately. Its `children` include both, in source order.

Use `each_child` for direct children or `each_descendant` for recursive traversal.
Both exclude the receiver, visit nodes in source order and return an enumerator
without a block. For example, `document.each_descendant(type: Hamli::TagNode)`
finds all tags, including those nested inside Ruby control flow.

Load the prototype linter with `require 'hamli/linter'`. `Hamli::Linter.new.call(text)` returns findings, parse errors and corrected text. Any parse error disables all edits.

Run `bundle exec ruby bin/compare path/to/haml-spec/tests.yml path/to/app/views`
to compare ordered Ruby snippets for controls and output, including inline tag
output. This does not compare attributes, text, interpolation or rendered HTML.
Only directory inputs with identical, nonempty Ruby lists across all three
parsers enter the batch timings. Files are parsed without executing their Ruby.

The benchmark reports an approximate Ruby heap delta for one parse with GC
disabled, not peak RSS. Set NODES=struct or NODES=data to compare alternative
constructors in the benchmark process. These variants measure construction
only and do not implement the location accessors.
