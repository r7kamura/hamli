#!/usr/bin/env ruby
# frozen_string_literal: true

require 'benchmark/ips'
require 'haml'
require 'hamli'

def template_paths
  Dir[File.expand_path('templates/*.haml', __dir__)]
end

def renderer(code)
  object = Object.new
  object.instance_eval(['def call', code, 'end'].join("\n"), __FILE__, __LINE__)
  object
end

def compiled_renderers(source)
  {
    haml: renderer(Haml::Engine.new.call(source)),
    hamli: renderer(Hamli.compile(source))
  }
end

def verify_render(path, renderers)
  return if renderers[:haml].call == renderers[:hamli].call

  raise "#{File.basename(path)}: rendered output differs"
end

def benchmark_render(path, renderers)
  puts File.basename(path)
  Benchmark.ips do |x|
    x.report('haml') { renderers[:haml].call }
    x.report('hamli') { renderers[:hamli].call }
    x.compare!
  end
end

template_paths.each do |path|
  renderers = compiled_renderers(File.read(path))
  verify_render(path, renderers)
  benchmark_render(path, renderers)
end
