# frozen_string_literal: true

require 'haml'
require 'tempfile'
require 'active_support/core_ext/string/output_safety'
require_relative 'support/template_rendering'

RSpec.describe Hamli do
  include TemplateRendering

  describe 'template options' do
    it 'restores a custom Tilt buffer when rendering fails' do
      scope = Object.new
      scope.instance_variable_set(:@buffer, 'original')
      template = Hamli::Template.new(outvar: '@buffer') { "- raise 'failed'" }

      expect { template.render(scope) }.to raise_error(RuntimeError, 'failed')
      expect(scope.instance_variable_get(:@buffer)).to eq('original')
    end

    it 'escapes interpolated safe HTML when use_html_safe is false' do
      template = Hamli::Template.new(use_html_safe: false) { '%p hello #{name}' }

      expect(template.render(Object.new, name: '<b>'.html_safe)).to eq("<p>hello &lt;b&gt;</p>\n")
    end

    it 'respects explicit interpolation escaping regardless of the default' do
      source = <<~'HAML'.chomp
        %p!== #{name}
        %p&== #{name}
      HAML
      template = Hamli::Template.new(escape_html: false) { source }

      expect(template.render(Object.new, name: '<&')).to eq("<p><&</p>\n<p>&lt;&amp;</p>\n")
    end
  end

  it 'keeps the next script line after compiling static CoffeeScript' do
    template = Hamli::Template.new { ":coffee\n  alert 9\n= __LINE__" }

    expect(template.render).to end_with("</script>\n3\n")
  end

  describe 'error locations' do
    {
      'a silent script' => "%p ready\n- if true\n  - raise",
      'an output script' => "%p ready\n- if true\n  = raise",
      'an attribute' => "%div\n  %p ready\n  %i{title: raise}",
      'a Ruby filter' => ":ruby\n  value = 1\n  raise",
      'a CoffeeScript filter' => ":coffee\n  ready()\n  \#{raise}",
      'a CSS filter' => ":css\n  p {\n    width: \#{raise}px;\n  }",
      'a JavaScript filter' => ":javascript\n  ready();\n  \#{raise}"
    }.each do |description, source|
      it "points to the failing line in #{description}" do
        template = Hamli::Template.new('item.haml', 1) { source }

        expect { template.render }.to raise_error(RuntimeError) do |error|
          expect(error.backtrace_locations.first).to have_attributes(path: 'item.haml', lineno: 3)
        end
      end
    end

    it 'includes the filename in an unsupported attribute error' do
      template = Hamli::Template.new(filename: 'app/views/pages/show.html.haml') { "%br\n%p{**attrs}" }
      expect { template.render(Object.new, attrs: { title: { foo: 1 } }) }
        .to raise_error(Hamli::UnsupportedFeatureError, 'app/views/pages/show.html.haml:2: Nested attributes') do |error|
          expect(error).to have_attributes(filename: 'app/views/pages/show.html.haml', location: have_attributes(slice: '{**attrs}'))
        end
    end

    [
      "%p(z=first\n  a=missing)",
      "%p{z: first,\n  a: missing}",
      "%p(z=first\n  a=second){b: missing}",
      "%p(z='one'\n  a=\"prefix\#{missing}\")",
      ".card(class=first\n  title=missing)"
    ].each do |source|
      it "reports the failing attribute line in #{source.inspect}" do
        template = Hamli::Template.new('example.haml', 1) { source }

        expect { template.render(Object.new, first: 1, second: 2) }.to raise_error(NameError, /missing/) do |error|
          expect(error.backtrace_locations.first.lineno).to eq(2)
        end
      end
    end

    it 'includes the Tilt template filename and line in a syntax error' do
      file = Tempfile.new(['bad', '.haml']).tap { |tempfile| tempfile.write("%div\n  %p\n %b") && tempfile.close }
      expect { Hamli::Template.new(file.path) }.to raise_error(Hamli::TemplateError, "#{file.path}:3: unexpected indentation") do |error|
        expect(error).to have_attributes(filename: file.path, line: 3, location: have_attributes(start_line: 3))
      end
    end

    it 'includes an explicit Tilt filename in a syntax error' do
      expect { Hamli::Template.new(filename: 'app/views/pages/show.html.haml') { '  %a' } }
        .to raise_error(Hamli::TemplateError, 'app/views/pages/show.html.haml:1: unexpected indentation')
    end

    it 'keeps the previous Tilt syntax error message without a filename' do
      expect { Hamli::Template.new { '  %a' } }
        .to raise_error(Hamli::TemplateError, 'Line 1: unexpected indentation')
    end
  end

  describe 'scope and helpers' do
    it 'provides the preserve helper through Tilt' do
      source = <<~HAML.chomp
        = preserve(text)
        != preserve(text)
      HAML
      text = "<b>a & b</b>\nsecond\r\nthird\n\n"
      expected = Haml::Template.new { source.dup }.render(Object.new, text:)

      expect(render(source, text:)).to eq(expected)
    end

    it 'does not override a preserve helper defined by the scope' do
      scope = Class.new { def preserve(_input) = 'user-defined' }.new
      expect(Hamli::Template.new { '= preserve("a\nb")' }.render(scope)).to eq("user-defined\n")
    end

    it 'renders a plain template in a frozen scope' do
      expect(Hamli::Template.new { '%p hi' }.render(Object.new.freeze)).to eq("<p>hi</p>\n")
    end
  end

  describe 'options' do
    def tilt_integration_options
      {
        default_encoding: 'UTF-8',
        mime_type: 'text/html',
        outvar: '_out',
        scope_class: Object
      }
    end

    it 'warns about a misspelled option name without changing the rendering' do
      rendered = nil
      expect do
        rendered = Hamli::Template.new(escape_hmtl: false) { '%p hi' }.render
      end.to output("Hamli: ignoring unknown or unsupported options: :escape_hmtl\n").to_stderr
      expect(rendered).to eq("<p>hi</p>\n")
    end

    it 'warns about an unsupported Haml option name' do
      expect do
        Hamli::Template.new(generator: Object.new) { '%p hi' }.render
      end.to output("Hamli: ignoring unknown or unsupported options: :generator\n").to_stderr
    end

    it 'does not warn about Tilt integration option names' do
      rendered = nil
      expect do
        rendered = Hamli::Template.new(**tilt_integration_options) { '%p hi' }.render
      end.not_to output.to_stderr
      expect(rendered).to eq("<p>hi</p>\n")
    end

    it 'does not warn about a supported option name' do
      rendered = nil
      expect do
        rendered = Hamli::Template.new(escape_html: false) { '%p= "<x>"' }.render
      end.not_to output.to_stderr
      expect(rendered).to eq("<p><x></p>\n")
    end
  end
end
