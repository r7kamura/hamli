# frozen_string_literal: true

require 'action_view'
require 'haml'
require 'haml/template'
require 'hamli/tilt'

RSpec.describe Hamli do
  let(:view) do
    record_class = stub_const('Record', Struct.new(:id) { def to_key = [id] })
    Struct.new(:record).new(record_class.new(1))
  end

  let(:contents) do
    [
      '', ' |', '/', '/ |', "/ |\n  x |",
      ' 本文', ' x |', " x |\n  y |", " |\n  x |", " |\n  = 1 |", " |\n  \#{1} |", " |\n  %b x",
      '= 1', '= 1 |', "= 1 + |\n  2 |", "= [1, |\n  2,\n  3]", '!= "<" |', "! |\n  x |",
      ' | |', '|', "\t|", "\t本文"
    ]
  end

  def expect_same_rendering(source)
    aggregate_failures(source.inspect) do
      expect(render(Hamli::Template, source)).to eq(render(Haml::Template, source))
    end
  end

  def render(template_class, source)
    template_class.new { source }.render(view)
  rescue ScriptError, Haml::Error, Hamli::TemplateError
    :error
  end

  [
    "%p{a: 1, |\n  b: 2}",
    "%p{a: 1, |\n\n  b: 2 |\n  }",
    "%p{a: 1,\n  b: 2, |\n  c: 3}",
    "%p{a: 'x |\n  y'}",
    "%p{a: 'x |\n\n  y'}",
    "%p{a: '日 |', |\n  b: '|'}",
    "%p{a: 1, |\n  b: 2}(c='3' |\n  d='4')",
    "%p( |\n  a='1' |\n  b='2')",
    "%p(a='x |\n  y' |\n  )",
    "%p(a='x |\n  y')",
    "%p(a=\"日\#{1 + |\n  2}\" |\n  )",
    "%p(a='x |\n  \#{1 + |\n  2}' |\n  )",
    "%p[record, |\n  :x |\n  ]",
    '%p{a: 1}',
    '%p'
  ].product(["\n", "\r\n"]).each do |attributes, newline|
    it "matches Haml for #{attributes.inspect} with #{newline.inspect} line endings" do
      contents.each do |content|
        source = "#{attributes}#{content}\n%q= __LINE__".gsub("\n", newline)
        expect_same_rendering(source)
      end
    end
  end
end
