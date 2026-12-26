# frozen_string_literal: true

require 'hamli/tilt'
require 'json'
require_relative 'support/tree_dump'

module HamlExamples
  LANGUAGES = {
    'HTML' => 'html',
    'Haml' => 'haml',
    'Local variables' => 'json',
    'Options' => 'json',
    'Parse errors' => 'text',
    'Syntax tree' => 'text'
  }.freeze

  def self.read(path)
    examples = {}
    blocks = nil
    lines = File.foreach(path, encoding: 'UTF-8', universal_newline: true)

    loop do
      line = lines.next
      if line.start_with?('## ')
        blocks = nil
      elsif line.start_with?('### ')
        title = line.chomp.delete_prefix('### ')
        raise "Duplicate heading: #{title}" if examples.key?(title)

        blocks = {}
        examples[title] = blocks
      elsif line.start_with?('#### ')
        raise "Missing example heading before #{line}" unless blocks

        read_section(lines, blocks, line.chomp.delete_prefix('#### '))
      elsif line.start_with?('```')
        raise "Missing section heading before #{line}"
      end
    end
    raise "No examples in #{path}" if examples.empty?

    examples
  end

  def self.read_section(lines, blocks, heading)
    name = heading.delete_suffix(' (no trailing newline)')
    raise "Duplicate section: #{name}" if blocks.key?(name)

    fence = lines.next
    fence = lines.next while fence.strip.empty?
    raise "Unexpected code fence for #{heading}" unless fence.chomp == "```#{LANGUAGES.fetch(name)}"

    content = +''
    while (line = lines.next).chomp != '```'
      content << line
    end
    blocks[name] = heading == name ? content : content.delete_suffix("\n")
  rescue StopIteration
    raise "Incomplete section: #{heading}"
  end
end

RSpec.describe 'Haml' do
  include TreeDump

  HamlExamples.read(File.join(__dir__, 'haml.md')).each do |title, blocks|
    raise "Missing Haml in #{title}" unless blocks.key?('Haml')
    raise "Expected HTML or parse errors in #{title}" unless blocks.key?('HTML') ^ blocks.key?('Parse errors')
    raise "Missing syntax tree in #{title}" if blocks.key?('HTML') && !blocks.key?('Syntax tree')
    raise "Empty parse errors in #{title}" if blocks['Parse errors']&.strip == ''
    raise "Missing HTML in #{title}" if !blocks.key?('HTML') && blocks.keys.intersect?(['Local variables', 'Options'])

    context title do
      let(:haml) do
        blocks.fetch('Haml')
      end

      it 'parses the template' do
        result = Hamli.parse(haml)
        expect(result.errors.map(&:message)).to eq(blocks.fetch('Parse errors', '').lines(chomp: true))
        expect(dump_tree(result.document)).to eq(blocks.fetch('Syntax tree')) if blocks.key?('Syntax tree')
      end

      if blocks.key?('HTML')
        it 'renders the expected HTML' do
          locals = JSON.parse(blocks.fetch('Local variables', '{}')).transform_keys(&:to_sym)
          options = JSON.parse(blocks.fetch('Options', '{}')).transform_keys(&:to_sym)
          expect(Hamli::Template.new(options) { haml }.render(Object.new, locals)).to eq(blocks.fetch('HTML'))
        end
      end
    end
  end
end
