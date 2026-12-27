# frozen_string_literal: true

require 'benchmark/ips'
require 'haml'
require 'hamli'

def renderer(code)
  object = Object.new
  object.instance_eval(['def call', code, 'end'].join("\n"), __FILE__, __LINE__)
  object
end

Dir[File.expand_path('templates/*.haml', __dir__)].each do |path|
  source = File.read(path)
  puts File.basename(path)

  haml = renderer(Haml::Engine.new.call(source))
  hamli = renderer(Hamli.compile(source))
  raise "#{File.basename(path)}: rendered output differs" unless haml.call == hamli.call

  Benchmark.ips do |x|
    x.report('haml') { haml.call }
    x.report('hamli') { hamli.call }
    x.compare!
  end
end
