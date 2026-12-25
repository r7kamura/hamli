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

Parsing alone needs no other gem. Hamli installs `prism` as its only
runtime dependency, and does not require Rails, Tilt or `erb`. The
compiler and the Tilt and Action View integrations use the optional
dependencies described under [Experimental compiler](#experimental-compiler).

## Public API for analysis tools

Use the following interfaces on this branch. The upcoming API may still
change before release.

- Require `hamli` and call `Hamli.parse(source)`. Read `success?`, `document`
  and `errors` on the returned `Hamli::ParseResult`.
- Start at the `Hamli::Document`. Use [traversal](#traversal) and concrete
  node types such as `Hamli::TagNode` and `Hamli::OutputNode` to read
  template data.
- Read `message` and `location` on each `Hamli::Diagnostic` in `errors`.
  Nodes and diagnostics both expose a [`Hamli::Location`](#source-locations).

Treat node constructors and the inheritance hierarchy as internal. For
example, use `each_child` to walk a tree without testing for
`Hamli::ContainerNode`. Leave parser construction (`Hamli::Parser.new`)
and code generation (`Hamli::Compiler` and `Hamli::Generator`) to Hamli.
Those three constants are private.

`Hamli::AttributeRenderer`, `Hamli::FilterCompiler`, `Hamli::Preserver`,
`Hamli::SafeHtmlEscaper` and `Hamli::Source` are also internal. They remain
accessible only because generated Ruby refers to them.

## Parsing a template

```ruby
require 'hamli'

source = "%article.post#intro\n  %h2= title\n"
result = Hamli.parse(source)

if result.success?
  document = result.document
  article = document.body.first
  p article.name # "article"
  p article.attributes.map(&:slice) # [".post", "#intro"]
  p article.body.map(&:slice) # ["%h2"]

  document.each_descendant(type: Hamli::OutputNode) do |output|
    p [output.ruby_source, output.location.start_line] # ["title", 2]
  end
else
  result.errors.each do |error|
    warn "#{error.location.start_line}:#{error.location.start_character_column} #{error.message}"
  end
end
```

`Hamli.parse` returns a `Hamli::ParseResult`.

| Input | `result.success?` | `result.document` |
| --- | --- | --- |
| Valid input, including empty input | `true` | A `Hamli::Document` |
| Syntax errors detected during parsing | `false` | A possibly incomplete document |
| Unsupported encoding or invalid byte sequence | `false` | `nil` |

Check `success?` before applying edits. If parsing cannot start, the original
text is available through `result.errors.first.location.source.text`.
Nodes, locations, diagnostics and their collections are frozen.
The source keeps a frozen copy of the text.
The parser does not validate all Haml and Ruby syntax.

### Parse diagnostics

Parsing returns diagnostics without raising a template exception. A linter
can report each diagnostic or raise its own exception. To convert the first
diagnostic to Hamli's template exception without loading the compiler,
use `Hamli::TemplateError`.

```ruby
require 'hamli'

result = Hamli.parse('=')
begin
  raise Hamli::TemplateError, result.errors.first unless result.success?
rescue Hamli::TemplateError => error
  puts error.message
end
```

This prints `Line 1: expected Ruby expression`.

## Experimental compiler

To generate Ruby from trusted templates, add `erb` (>= 4.0) to your Gemfile.

```ruby
gem 'erb', '>= 4.0'
```

Require `hamli` for both parsing and compilation. Hamli loads the compiler
and `erb` on the first call to `Hamli.compile`. Generated Ruby also calls
`ERB::Escape` and `ERB::Util` while rendering, so keep `erb` in the
Gemfile of the process that runs the generated Ruby, not only in the
process that compiles the template.

```ruby
require 'hamli'

p Hamli.compile('%p= title').class
```

The result is a `String` of Ruby code. To run cached Ruby in a separate
process, require `hamli/compiler` first. Requiring only `hamli` leaves
`erb` unloaded. For example, given the cached output of `Hamli.compile('%p= title')`:

```ruby
require 'hamli/compiler'

title = 'A & B'
puts eval(File.read('cached.rb'), binding, 'cached.rb')
```

This prints `<p>A &amp; B</p>`.

The previous `hamli/engine` require path
still works, but the experimental `Hamli::Engine` class has been removed.
Use `Hamli.compile(source, **options)` instead. Generated code can call internal
attribute helpers, so regenerate cached Ruby when upgrading Hamli.

For Tilt, add `tilt` alongside `erb` and require `hamli/tilt`.

```ruby
gem 'erb', '>= 4.0'
gem 'tilt'
```

In a Rails application, add `erb` as above and require `hamli/rails` to
register the Action View handler and make `capture_haml`,
`find_and_preserve`, `precede`, `preserve`, `succeed`, and `surround`
available in views. To use Action View without Rails, also add
`actionview` to your Gemfile. Both integrations use the `.hamli`
extension and leave existing `.haml` handlers in place. When Haml is
also loaded, its Rails helpers take precedence regardless of require
order, so `.hamli` templates use Haml's helpers too; Hamli provides
its own helpers only when Haml's are not loaded.

This prototype supports a subset of Haml. Filters, error reporting and
whitespace handling still differ from Haml. Review rendered output before
switching templates.

### Escaping

By default, with `escape_html` and `escape_attrs` enabled, Hamli escapes
output expressions, interpolated text and dynamic attribute values, and
rejects attribute names containing characters such as spaces, quotes, `=`
or `/`. An `html_safe` value is still escaped when used as an attribute
value.

This covers HTML syntax only. It does not make the following safe:

- `!=` and the other `!` forms, which insert raw HTML on purpose, and
  disabling `escape_html` or `escape_attrs`.
- Interpolation inside filters other than `:escaped`, such as `:plain`,
  `:javascript` and `:markdown`.
- Attribute names and values with a meaning of their own, such as an
  `onclick` key or a `javascript:` URL in a dynamic attribute hash.
  Do not pass an untrusted hash as attributes.
- Values interpolated inside `%script` or `%style`, which are escaped as
  HTML text, not as JavaScript or CSS.

### Handling errors

`Hamli.parse` reports invalid nesting under a complete output expression
such as `%p= 1` in `result.errors`. An output block such as `= helper do`
can still have children.

When compiling or rendering, replace rescues for `NotImplementedError`
with the appropriate exception.

- `Hamli::TemplateError` reports the first parse diagnostic.
- `Hamli::UnsupportedFeatureError` reports an unsupported feature such
  as an unknown filter. It inherits directly from `StandardError`.
- `LoadError` still indicates a missing filter dependency or runtime.

Both Hamli exceptions expose `line` (one-based), `location`, and `filename`.
Pass `filename:` to `Hamli.compile` to include it in the error message, as
in `app/views/pages/show.html.hamli:3: unexpected indentation`. Without a
filename, the message keeps the previous form, such as
`Line 3: unexpected indentation`. The Tilt integration uses the template
file (or an explicit `filename:` option), and the Rails integration uses the
template identifier. To handle both together and report the line of each
failure, use this pattern.

```ruby
require 'hamli'

['=', ":unknown\n  text"].each do |source|
  Hamli.compile(source)
rescue Hamli::TemplateError, Hamli::UnsupportedFeatureError => error
  p [error.class, error.line]
end
```

### CoffeeScript

Add `tilt` and `coffee-script` to your Gemfile and install a
JavaScript runtime supported by ExecJS, such as Node.js. Both `:coffee`
and `:coffeescript` compile CoffeeScript into a `<script>` element.

```haml
:coffee
  square = (x) -> x * x

:coffeescript
  alert #{count}
```

Hamli converts static blocks when compiling the template. Blocks with
Ruby expressions are converted on each render. Interpolated values go
directly into the CoffeeScript source, so use only trusted values.
Parsing and other filters do not load the CoffeeScript compiler.

### ERB

Add `tilt` alongside `erb` to compile `:erb` filters. Tilt selects the ERB
engine and may use Erubi when installed, which can change newline trimming.

```haml
- greeting = 'Hello'
:erb
  <p><%= greeting %>, <%= ERB::Util.html_escape(name) %></p>
```

ERB shares the template's locals, instance variables and helpers. Hamli
leaves `#{...}` in the filter text alone and inserts the result as HTML.
Escape untrusted values inside ERB.

### Markdown

Add `tilt` and a Markdown engine such as `redcarpet` to your Gemfile.
Hamli uses Tilt's Markdown engine only for `:markdown` filters.

```haml
:markdown
  # Welcome

  Hello, **#{name}**!
```

Hamli converts static Markdown at compile time. When the body contains
Ruby expressions, Hamli interpolates them before converting the whole
body at render time. The result can contain raw HTML, so use trusted input.

### Sass and SCSS filters

Add `tilt` and a Sass compiler supported by Tilt to your Gemfile. The
compatibility tests use `tilt` 2.10.0 and `sass` 3.7.4. Other compilers
such as `sass-embedded` can format CSS differently.

```haml
:sass
  .card
    padding: 2px
:scss
  .card { color: #{color}; }
```

Each filter produces a `<style>` element. Hamli converts static stylesheets
when compiling the template. With Ruby interpolation, Hamli evaluates the
expressions without HTML escaping and converts the result on each render.
Use trusted values. Parsing and templates without these filters do not
load a Sass compiler.

## Traversal

- `each_child` visits direct children. `children` returns them as an array.
- `each_descendant` visits all descendants, including those below nodes that
  do not match the optional `type:` filter.
- Both methods exclude the receiver, visit nodes in source order and return
  an enumerator when called without a block.
- A tag's children include its attributes followed by its body. Use `body`
  to visit only the content nested inside a tag.

## Source locations

For example, the tag after `猫\n` starts at byte 4 and character 2 in UTF-8.
Both ranges below select `"%p"`.

```ruby
require 'hamli'

source = "猫\n%p Hello"
location = Hamli.parse(source).document.each_descendant(type: Hamli::TagNode).first.location
p source.byteslice(location.start_byte_offset...location.end_byte_offset)
p source[location.start_character_offset...location.end_character_offset]
```

`node.slice` returns the original text covered by `node.location`.
A tag covers its header. A script covers the Ruby after its marker.
Script, text and interpolated text nodes expose the original marker through
`operator` and its span through `operator_location`. Both are `nil` for
text without a marker.

- `DoctypeNode#type` and `FilterNode#name` return lowercase strings.
  Use `type_location` and `name_location` for the original spelling.
  A bare `!!!` has no explicit type, so both type methods return `nil`.
- On tags, `inner_whitespace_control?` and `outer_whitespace_control?`
  report explicit `<` and `>` markers, independent of compiler settings.

- `start_byte_offset` and `end_byte_offset` count bytes from 0 for
  `String#byteslice`. `start_character_offset` and `end_character_offset`
  count characters from 0 for `String#[]`. Both end offsets are exclusive.
  `byte_length` and `character_length` measure the same span in each unit.
- `byte_subrange(range)` returns a new location inside this one. The range
  counts bytes from the start of the location, as in `String#byteslice`.
  For example, `tag.location.byte_subrange(0...4)` selects `%div`.
  A range outside the location raises `RangeError`.
- `start_line` and `end_line` count from 1. Columns count from 0 in bytes
  (`start_byte_column`, `end_byte_column`) or Ruby characters
  (`start_character_column`, `end_character_column`).
  After a final newline it is column 0 of the next line. LF, CRLF and CR
  each count as a single line break.
- Locations refer to the original input, including CRLF. On script nodes,
  `ruby_source` joins continuation lines. Use the original locations when
  editing because offsets in joined Ruby may differ.

## Control flow

For a silent Ruby line (`-`), `ControlNode#continuation?` checks whether
the first Ruby token is `else`, `elsif`, `ensure`, `in`, `rescue` or `when`.
An isolated `else` also returns true. A modifier such as `x rescue nil`
returns false.

`ControlNode#case_statement?` checks whether the first `case` keyword
starts the line or immediately follows an assignment operator, as in
`x[0] = case value`. Both predicates use the joined `ruby_source` and
ignore keywords in literal text and comments.

These checks classify individual lines. They do not validate branch order
or determine where to insert `end`. Walk each parent's `body` in source
order to handle sibling and nested branches. Comments retain their
original positions in the tree.

## Attributes and embedded Ruby

```ruby
require 'hamli'

tag = Hamli.parse('%a.button(href=url disabled)= label').document.body.first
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

## Development

Run `bundle exec rspec` and `bundle exec rubocop` to check changes.
