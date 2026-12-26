# Hamli

Hamli parses and renders [Haml](https://haml.info/) templates in Ruby.

## Installation

Hamli requires Ruby 3.3 or later. Rendering templates also requires `erb` 4.0 or later.

Add these gems to your Rails application's Gemfile:

```ruby
gem 'erb', '>= 4.0'
gem 'hamli', require: 'hamli/rails'
```

Run `bundle install` and restart the Rails server.

## Usage

Use the `.hamli` extension for Rails views. Existing `.haml` views keep their current template handler.

For example, in `app/views/posts/show.html.hamli`:

```haml
%article
  %h1= @post.title
  %p= @post.body
```

See the [Haml guide](docs/haml.md) for syntax and examples.
