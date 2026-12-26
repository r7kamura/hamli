# frozen_string_literal: true

require_relative 'lib/hamli/version'

Gem::Specification.new do |spec|
  spec.name = 'hamli'
  spec.version = Hamli::VERSION
  spec.authors = ['Ryo Nakamura']
  spec.email = ['r7kamura@gmail.com']

  spec.summary = 'A Haml parser with source locations for static analysis.'
  spec.homepage = 'https://github.com/r7kamura/hamli'
  spec.license = 'MIT'
  spec.required_ruby_version = '>= 3.3.0'

  spec.metadata['homepage_uri'] = spec.homepage
  spec.metadata['source_code_uri'] = spec.homepage
  spec.metadata['changelog_uri'] = "#{spec.homepage}/releases"

  spec.files = Dir.chdir(File.expand_path(__dir__)) do
    %w[LICENSE.txt README.md VERSION] + Dir['lib/**/*.rb']
  end
  spec.require_paths = ['lib']
  spec.metadata['rubygems_mfa_required'] = 'true'

  spec.add_dependency 'erb', '>= 4.0'
  spec.add_dependency 'prism', '>= 1.1.0'
end
