#!/usr/bin/env ruby
# frozen_string_literal: true

require 'benchmark/ips'
require 'haml'
require 'hamli'

def template_paths
  Dir[File.expand_path('templates/*.haml', __dir__)]
end

def verify_parse(path, source)
  Haml::Parser.new({}).call(source)
  return if Hamli.parse(source).success?

  raise "#{File.basename(path)}: Hamli.parse failed"
end

def benchmark_parse(path, source)
  puts File.basename(path)
  Benchmark.ips do |x|
    x.report('haml') { Haml::Parser.new({}).call(source) }
    x.report('hamli') { Hamli.parse(source) }
    x.compare!
  end
end

template_paths.each do |path|
  source = File.read(path)
  verify_parse(path, source)
  benchmark_parse(path, source)
end
