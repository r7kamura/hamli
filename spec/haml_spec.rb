# frozen_string_literal: true

require 'hamli/tilt'
require 'json'
require_relative 'support/tree_dump'

module HamlExamples
  BLOCKS = ['error', 'haml', 'haml no-newline', 'html', 'json locals', 'json options', 'tree'].freeze

  def self.read(path)
    examples = {}
    title = nil
    block = nil

    File.foreach(path, encoding: 'UTF-8', universal_newline: true).with_index(1) do |line, number|
      if block
        if line.chomp == '```'
          block = nil
        else
          examples.fetch(title).fetch(block) << line
        end
      elsif line.start_with?('## ')
        title = line.strip.delete_prefix('## ')
        raise "Duplicate heading at #{path}:#{number}" if examples.key?(title)

        examples[title] = {}
      elsif line.start_with?('```')
        block = line.chomp.delete_prefix('```')
        raise "Unexpected fence at #{path}:#{number}" unless title && BLOCKS.include?(block)
        raise "Duplicate block at #{path}:#{number}" if examples.fetch(title).key?(block)

        examples.fetch(title)[block] = +''
      end
    end
    raise "Unclosed block in #{title}" if block
    raise "No examples in #{path}" if examples.empty?

    examples
  end
end

RSpec.describe 'Haml' do
  include TreeDump

  HamlExamples.read(File.join(__dir__, 'haml.md')).each do |title, blocks|
    raise "Expected one input in #{title}" unless blocks.key?('haml') ^ blocks.key?('haml no-newline')
    raise "Missing expectation in #{title}" unless blocks.keys.intersect?(%w[tree html error])
    raise "Cannot render invalid input in #{title}" if blocks.key?('error') && blocks.key?('html')
    raise "Missing HTML in #{title}" if !blocks.key?('html') && blocks.keys.any? { |key| key.start_with?('json ') }

    context title do
      let(:haml) do
        blocks.fetch('haml') { blocks.fetch('haml no-newline').delete_suffix("\n") }
      end

      if blocks.key?('tree') || blocks.key?('error')
        it 'parses the template' do
          result = Hamli.parse(haml)
          expect(result.errors.map(&:message)).to eq(blocks.fetch('error', '').lines(chomp: true))
          expect(dump_tree(result.document)).to eq(blocks.fetch('tree')) if blocks.key?('tree')
        end
      end

      if blocks.key?('html')
        it 'renders the expected HTML' do
          locals = JSON.parse(blocks.fetch('json locals', '{}')).transform_keys(&:to_sym)
          options = JSON.parse(blocks.fetch('json options', '{}')).transform_keys(&:to_sym)
          expect(Hamli::Template.new(options) { haml }.render(Object.new, locals)).to eq(blocks.fetch('html'))
        end
      end
    end
  end
end
