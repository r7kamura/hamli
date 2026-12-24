# frozen_string_literal: true

require 'haml'
require_relative '../support/parser_samples'

RSpec.describe Hamli::Parser do
  # Only compare control and output expressions, including inline tag output.
  def haml_expressions(node)
    value = node.value
    code = case node.type
           when :script, :silent_script then value[:text]
           when :tag then value[:value] if value[:parse]
           end
    [code&.strip].compact + node.children.flat_map { |child| haml_expressions(child) }
  end

  def hamli_expressions(node, source)
    return [] unless node.is_a?(Array)

    expressions = []
    if node.first(2) == %i[hamli position]
      _, _, start, finish, inner = node
      if %i[control output].include?(inner[1])
        code = source[start...finish]
        expect(code).to eq(inner[3])
        expressions << code
      end
    end
    expressions + node.flat_map { |child| hamli_expressions(child, source) }
  end

  {
    'post list' => ParserSamples::ASCII,
    'post list with multibyte text' => ParserSamples::JAPANESE,
    'consecutive lists' => ParserSamples::JAPANESE * 2,
    'conditional branches' => "- if user\n  = user.name\n- else\n  = guest_name\n",
    'nested blocks' => "- groups.each do |group|\n  - group.users.each do |user|\n    %p= user.name\n"
  }.each do |name, source|
    it "extracts the same Ruby as Haml for #{name}" do
      expected = haml_expressions(Haml::Parser.new({}).call(source))
      expect(expected).not_to be_empty
      expect(hamli_expressions(described_class.new.call(source), source)).to eq(expected)
    end
  end
end
