# Hamli

Hamli is a [Haml](https://haml.info/) parser and compiler for Ruby.

## Installation

Hamli requires Ruby 3.3 or later.

Add Hamli to your Rails application's Gemfile:

```ruby
gem 'hamli'
```

Run `bundle install` and restart the Rails server.

## Usage

Hamli renders `.haml` views.

For example, in `app/views/posts/show.html.haml`:

```haml
%article
  %h1= @post.title
  %p= @post.body
```

See the [Haml guide](docs/haml_guide.md) for syntax and examples.
