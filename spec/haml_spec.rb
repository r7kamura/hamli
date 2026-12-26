# frozen_string_literal: true

require 'hamli/tilt'
require 'json'
require_relative 'support/tree_dump'

module HamlExamples
  MARKER = /[0-9]\uFE0F\u20E3/
  LANGUAGES = {
    'Error ranges' => 'text',
    'HTML' => 'html',
    'Haml' => 'haml',
    'Interpolations' => 'json',
    'Local variables' => 'json',
    'Options' => 'json',
    'Parse errors' => 'text',
    'Syntax tree' => 'text'
  }.freeze

  def self.read(path)
    examples = {}
    relative_path = File.join(File.basename(File.dirname(path)), File.basename(path))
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
          label = line.chomp
          name = label.delete_suffix(' (no trailing newline)')
          next unless LANGUAGES.key?(name)

          if name == 'Haml'
            blocks = {}
            examples["#{heading} (#{relative_path}:#{file.lineno})".strip] = blocks
          end
          raise "Missing Haml before #{label} at line #{file.lineno}" unless blocks

          read_section(file, blocks, label, name)
        end
      end
    end
    raise "No examples in #{path}" if examples.empty?

    examples.each_value do |blocks|
      resolve_markers(blocks) if blocks['Error ranges']&.match?(MARKER)
    end
    examples
  end

  def self.resolve_markers(blocks)
    positions = {}
    blocks['Haml'] = blocks.fetch('Haml').lines.map.with_index(1) do |line, number|
      line.gsub(MARKER) do |marker|
        raise "Duplicate marker #{marker}" if positions.key?(marker)

        column = Regexp.last_match.pre_match.gsub(MARKER, '').length
        positions[marker] = "#{number}:#{column}"
        ''
      end
    end.join
    blocks['Error ranges'] = blocks.fetch('Error ranges').gsub(MARKER) { |marker| positions.fetch(marker) }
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

  def error_range(error)
    location = error.location
    "#{location.start_line}:#{location.start_character_column}...#{location.end_line}:#{location.end_character_column}"
  end

  def interpolation_slices(document)
    document.each_descendant(type: Hamli::InterpolationNode).map do |node|
      [node.slice, node.content_location.slice]
    end
  end

  guide = HamlExamples.read(File.expand_path('../docs/haml.md', __dir__))
  specifications = HamlExamples.read(File.join(__dir__, 'haml.md'))

  guide.each do |title, blocks|
    raise "Missing HTML in #{title}" unless blocks.key?('HTML')
  end

  guide.merge(specifications).each do |title, blocks|
    raise "Missing expectation in #{title}" unless blocks.keys.intersect?(['HTML', 'Syntax tree', 'Parse errors', 'Interpolations'])
    raise "Cannot render invalid Haml in #{title}" if blocks.key?('HTML') && blocks.key?('Parse errors')
    raise "Missing parse errors in #{title}" if blocks.key?('Error ranges') && !blocks.key?('Parse errors')
    raise "Empty parse errors in #{title}" if blocks['Parse errors']&.strip == ''
    raise "Missing HTML in #{title}" if !blocks.key?('HTML') && blocks.keys.intersect?(['Local variables', 'Options'])

    context title do
      let(:haml) do
        blocks.fetch('Haml')
      end

      it 'parses the template' do
        result = Hamli.parse(haml)
        expect(result.errors.map(&:message)).to eq(blocks.fetch('Parse errors', '').lines(chomp: true))
        expect(result.errors.map { |error| error_range(error) }).to eq(blocks.fetch('Error ranges').lines(chomp: true)) if blocks.key?('Error ranges')
        expect(interpolation_slices(result.document)).to eq(JSON.parse(blocks.fetch('Interpolations'))) if blocks.key?('Interpolations')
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
