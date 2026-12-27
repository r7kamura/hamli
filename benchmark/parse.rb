# frozen_string_literal: true

require 'benchmark/ips'
require 'haml'
require 'hamli'

Dir[File.expand_path('templates/*.haml', __dir__)].each do |path|
  source = File.read(path)
  puts File.basename(path)

  Haml::Parser.new({}).call(source)
  raise "#{File.basename(path)}: Hamli.parse failed" unless Hamli.parse(source).success?

  Benchmark.ips do |x|
    x.report('haml') { Haml::Parser.new({}).call(source) }
    x.report('hamli') { Hamli.parse(source) }
    x.compare!
  end
end
