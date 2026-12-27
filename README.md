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

## Syntax tree

This simplified tree covers the example above starting at `%article`.

```text
@ Document (0...45)
└── body
    └── @ TagNode (0...8)
        ├── name: "article"
        └── body
            ├── @ TagNode (11...14)
            │   ├── name: "h1"
            │   └── body
            │       └── @ OutputNode (16...27)
            │           └── "@post.title"
            └── @ TagNode (30...32)
                ├── name: "p"
                └── body
                    └── @ OutputNode (34...44)
                        └── "@post.body"
```

Hamli tracks the source location of each node. [rubocop-haml](https://github.com/r7kamura/rubocop-haml) uses these locations to inspect and autocorrect Ruby code in Haml templates.

## Performance

We compared [Hamli 1.0.0](https://github.com/r7kamura/hamli/tree/7417bba) with Haml 7.5.2 using a [typical Haml template](benchmark/templates/typical.haml) on Ruby 4.1.0 with YJIT enabled.

Each pair shows throughput relative to Haml for that operation. Higher is faster.

```text
Parse    Haml   ██████                       1.00×
         Hamli  ███████████                  1.81×

Compile  Haml   ██████                       1.00×
         Hamli  ███████████████████████████  4.52×

Render   Haml   ██████                       1.00×
         Hamli  ███████                      1.12×
```

Compilation includes parsing. Rendering uses precompiled templates. See [all eight templates and results with YJIT on and off](docs/performance.md).
