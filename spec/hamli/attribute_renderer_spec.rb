# frozen_string_literal: true

require 'haml'
require 'hamli/attribute_renderer'
require 'hamli/tilt'

RSpec.describe Hamli::AttributeRenderer do
  def attribute_locals(name)
    {
      first: { name.to_sym => { a: 1 } },
      missing: { name => nil },
      nested: { name => { a: { x: 1 }, b: 2 } },
      replacement: { name => { a: { y: 3 } } },
      second: { name => { 'b' => 2 } },
      text: { name => 'text' },
      values: { a: 1 }
    }
  end

  %w[aria data].each do |name|
    [
      "%a{first, #{name}: {b: 2}}",
      '%a{first, second}',
      "%a(#{name}=values){#{name}: {b: 2}}",
      "%a{first, '#{name}' => {'a' => 2, 'b' => 3}}",
      "%a{first, #{name}: {a: 2, b: 3}}",
      '%a{nested, replacement}',
      "%a{first, #{name}: 'text'}",
      "%a{first, #{name}: nil}",
      '%a{missing, first, second}',
      '%a{text, first, second}',
      "%a{**first, #{name}: {b: 2}}"
    ].each do |source|
      it "renders #{name} like Haml for #{source}" do
        locals = attribute_locals(name)
        expected = Haml::Template.new { source }.render(Object.new, locals)

        expect(Hamli::Template.new { source }.render(Object.new, locals)).to eq(expected)
      end
    end
  end
end
