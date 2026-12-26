# Hamli

Hamli is a [Haml](https://haml.info/) parser and compiler for Ruby.

## Installation

Add Hamli to your Gemfile:

```ruby
gem 'hamli'
```

## Usage

In Rails, Hamli automatically renders `.haml` views.

```haml
-# app/views/posts/show.html.haml
%article
  %h1= @post.title
  %p= @post.body
```

See the [Haml guide](docs/haml_guide.md) for syntax and examples.

Hamli tracks the exact source location of each syntax tree node. [rubocop-haml](https://github.com/r7kamura/rubocop-haml) uses this information to inspect and autocorrect Ruby code in Haml templates.
