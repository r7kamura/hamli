# Benchmark

These scripts compare Haml and Hamli with the same templates.

## Setup

From the repository root:

```
bundle install
```

## Run

```
bundle exec ruby benchmark/parse.rb
bundle exec ruby benchmark/compile.rb
bundle exec ruby benchmark/render.rb
```

Each script reads the files in benchmark/templates in name order. Loading those files is outside the measured section. Templates assign their own values, and both engines use their default options. Before timing, `parse.rb` checks that both parsers accept each template and `render.rb` checks that both engines produce the same HTML.

## Measurements

- parse.rb compares Haml::Parser.new({}).call with Hamli.parse.
- compile.rb compares Haml::Engine.new.call with Hamli.compile. Both calls include parsing.
- render.rb compiles each template once, then compares repeated rendering of the compiled methods.

## Templates

- `static.haml` uses only nested tags and literal text.
- `simple.haml` renders the same article with a local variable.
- `interpolation.haml` embeds two values in a sentence, including text that needs HTML escaping.
- `attributes.haml` writes the link attributes on one line.
- `multiline_attributes.haml` splits the same attributes across lines.
- `dynamic_attributes.haml` passes the same attributes as a Hash at runtime.
- `control_flow.haml` uses a conditional and a loop.
- `typical.haml` renders a post index with navigation, tags, and comment counts. Rendering includes building the sample data.
