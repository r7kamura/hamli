# Hamli

Yet another implementation for [Haml](https://github.com/haml/haml) template language.

Hamli is used by [Hamlcop](https://github.com/r7kamura/hamlcop).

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
character offsets select the original Ruby code.

Run `bundle exec ruby bin/benchmark` to compare elapsed time and allocated
objects per parse. Each sample repeats a six-line post list with an ASCII
or Japanese heading. The script reports medians over five rounds after
warmup, including parser construction. Compare results on the same machine
and Ruby version. These measurements exclude compilation and rendering.

### Experimental AST

Load the prototype explicitly with `require 'hamli/experimental'` and call
`Hamli.parse(text)`. Check `result.success?` before using `result.value`.
Errors include a location and leave a partial tree. Only indentation, simple
tags, class/id shortcuts, text and single-line output/control are in scope.
This is not a validator. A successful parse does not guarantee Haml compatibility.

Locations refer to the original input, including CRLF. A tag spans its header
and an expression spans the Ruby after the marker. Byte offsets are zero-based
and end-exclusive. Lines start at 1 and character columns at 0.

Run `bundle exec ruby bin/compare path/to/haml-spec/tests.yml path/to/app/views`
to compare ordered Ruby snippets for controls and output, including inline tag
output. This does not compare attributes, text, interpolation or rendered HTML.
Only directory inputs with identical, nonempty Ruby lists across all three
parsers enter the batch timings. Files are parsed without executing their Ruby.

The benchmark reports an approximate Ruby heap delta for one parse with GC
disabled, not peak RSS. Set NODES=struct or NODES=class to compare alternative
constructors in the benchmark process. These variants measure construction
only and do not implement the location accessors.
