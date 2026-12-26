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

Each script reads the files in benchmark/templates in name order. Loading those files is outside the measured section. Templates assign their own values, and both engines use their default options. Before measuring, each script checks that both engines accept the same input. render.rb also checks that both engines produce the same output.

## Measurements

- parse.rb compares Haml::Parser.new({}).call with Hamli.parse.
- compile.rb compares Haml::Engine.new.call with Hamli.compile. Both calls include parsing.
- render.rb compiles each template once, then compares repeated rendering of the compiled methods.

## Templates

- simple.haml uses nested tags and a local value.
- attributes.haml writes attribute keys in the template.
- dynamic_attributes.haml passes a Hash whose keys are determined at runtime.
- control_flow.haml uses a conditional and a loop.
