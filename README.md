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
