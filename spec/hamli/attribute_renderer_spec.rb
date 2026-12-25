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

  def ampersand_locals
    {
      hash: { data: { href: true } },
      new: { foo: { 'bar&baz' => 'hoge' } },
      old: { disabled: true },
      value: 'hoge'
    }
  end

  [
    "%a{ 'bar&baz' => 'hoge' }",
    "%a{ 'bar&baz' => value }",
    "%a{ data: { 'bar&baz' => 'hoge' } }",
    "%a{ aria: { 'bar&baz' => 'hoge' } }",
    "%a{ 'data-bar&baz' => 'hoge' }",
    '%a(data=new){ hash, data: old }'
  ].each do |source|
    it "renders an attribute name containing & like Haml for #{source}" do
      expected = Haml::Template.new { source }.render(Object.new, ampersand_locals)

      expect(Hamli::Template.new { source }.render(Object.new, ampersand_locals)).to eq(expected)
    end
  end

  [
    'bar baz',
    'bar"baz',
    "bar'baz",
    'bar=baz',
    'bar/baz',
    'bar>baz',
    "bar\tbaz",
    ''
  ].each do |name|
    it "rejects an unsafe attribute name #{name.inspect}" do
      source = '%a{ attributes }'

      expect do
        Hamli::Template.new { source }.render(Object.new, { attributes: { name => 'hoge' } })
      end.to raise_error(ArgumentError, 'Invalid attribute name')
    end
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

    [
      "%a{ { #{name}: { foo: { bar: 2 } } }, #{name}: { 'foo-bar' => 2 } }",
      "%a{ { #{name}: { 'foo-bar' => 1 } }, #{name}: { foo: { bar: 2 } } }",
      "%a{ { #{name}: { foo: { bar: 1 } } }, #{name}: { 'foo-bar' => 2 } }",
      "%a{ #{name}: { 'foo-bar' => 1, foo: { bar: 2 } } }",
      "%a{ #{name}: { foo: { bar: 2 }, 'foo-bar' => 1 } }",
      "%a{ #{name}: { foo_bar: 1, foo: { bar: 2 } } }",
      "%a{ #{name}: { foo: { 'bar-baz' => 1, bar: { baz: 2 } }, 'foo-bar-baz' => 3 } }",
      "%a{ { #{name}: { foo: { bar: { baz: 2 } } } }, #{name}: { 'foo-bar-baz' => 2 } }",
      "%a{ #{name}: { 'foo-bar' => 1, foo: { bar: x } } }",
      ".c#i{ #{name}: { foo: { bar: 2 }, 'foo-bar' => 1 } }",
      "- h = { #{name}: { 'foo-bar' => 1 } }\n%a{ h, #{name}: { foo: { bar: 2 } } }",
      "- h = { 'foo-bar' => 1 }\n%a(#{name}=h){ #{name}: { foo: { bar: 2 } } }",
      "- a = { #{name}: { 'foo-bar' => 1 } }\n- b = { #{name}: { foo: { bar: 2 } } }\n- c = { #{name}: { 'foo-bar' => 3 } }\n%a{ a, b, c }",
      "%a{ #{name}: { nil => 3 } }",
      "%a{ #{name}: { nil => true } }",
      "%a{ #{name}: { nil => false } }",
      "%a{ #{name}: { foo: { nil => 3 } } }",
      "%a{ #{name}: { foo_bar: { nil => true } } }",
      "%a{ #{name}: { foo: { nil => { nil => 3 } } } }"
    ].each do |source|
      it "renders #{name} like Haml for #{source.inspect}" do
        locals = attribute_locals(name).merge(x: 5)
        expected = Haml::Template.new { source }.render(Object.new, locals)

        expect(Hamli::Template.new { source }.render(Object.new, locals)).to eq(expected)
      end
    end

    it "renders #{name} with a nil key like Haml in xhtml" do
      source = "%a{ #{name}: { nil => true } }"
      expected = Haml::Template.new(format: :xhtml) { source }.render

      expect(Hamli::Template.new(format: :xhtml) { source }.render).to eq(expected)
    end
  end
end
