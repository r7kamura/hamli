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
    heading = nil

    File.open(path, encoding: 'UTF-8', universal_newline: true) do |file|
      while (line = file.gets)
        if (match = line.match(/\A#+ (.+)/))
          heading = match[1]
          blocks = nil
        elsif line.start_with?('```')
          raise "Missing label at line #{file.lineno}"
        else
          label = line.chomp.delete_prefix('<summary>').delete_suffix('</summary>')
          name = label.delete_suffix(' (no trailing newline)')
          next unless LANGUAGES.key?(name)

          if name == 'Haml'
            blocks = {}
            examples["#{heading} (spec/haml.md:#{file.lineno})".strip] = blocks
          end
          raise "Missing Haml before #{label} at line #{file.lineno}" unless blocks

          read_section(file, blocks, label, name)
        end
      end
    end
    raise "No examples in #{path}" if examples.empty?

    examples
  end

  def self.read_section(file, blocks, label, name)
    raise "Duplicate section: #{name}" if blocks.key?(name)

    fence = file.readline
    fence = file.readline while fence.strip.empty?
    raise "Unexpected code fence for #{label}" unless fence.chomp == "```#{LANGUAGES.fetch(name)}"

    content = +''
    while (line = file.readline).chomp != '```'
      content << line
    end
    blocks[name] = label == name ? content : content.delete_suffix("\n")
  rescue StopIteration
    raise "Incomplete section: #{label}"
  end
end

RSpec.describe 'Haml' do
  include TreeDump

  HamlExamples.read(File.join(__dir__, 'haml.md')).each do |title, blocks|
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
