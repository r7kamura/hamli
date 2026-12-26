#!/usr/bin/env ruby
# frozen_string_literal: true

require 'benchmark/ips'
require 'haml'
require 'hamli'

def template_paths
  Dir[File.expand_path('templates/*.haml', __dir__)]
end

def verify_compile(source)
  Haml::Engine.new.call(source)
  Hamli.compile(source)
end

def benchmark_compile(path, source)
  puts File.basename(path)
  Benchmark.ips do |x|
    x.report('haml') { Haml::Engine.new.call(source) }
    x.report('hamli') { Hamli.compile(source) }
    x.compare!
  end
end

template_paths.each do |path|
  source = File.read(path)
  verify_compile(source)
  benchmark_compile(path, source)
end
