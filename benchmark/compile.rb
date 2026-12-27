# frozen_string_literal: true

require 'benchmark/ips'
require 'haml'
require 'hamli'

Dir[File.expand_path('templates/*.haml', __dir__)].each do |path|
  source = File.read(path)
  puts File.basename(path)

  Benchmark.ips do |x|
    x.report('haml') { Haml::Engine.new.call(source) }
    x.report('hamli') { Hamli.compile(source) }
    x.compare!
  end
end
