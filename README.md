# Hamli

Hamli is a [Haml](https://haml.info/) parser and compiler for Ruby.

## Installation

Add Hamli to your Gemfile:

```ruby
gem 'hamli'
```

Run `bundle install`.

## Usage

In Rails, Hamli automatically renders `.haml` views.

For example, in `app/views/posts/show.html.haml`:

```haml
%article
  %h1= @post.title
  %p= @post.body
```

See the [Haml guide](docs/haml_guide.md) for syntax and examples.
