# frozen_string_literal: true

require 'hamli/tilt'

RSpec.describe Hamli do
  def supported_options
    {
      attr_quote: "'",
      autoclose: %w[br],
      buffer: '_buf',
      disable_capture: true,
      escape_attrs: false,
      escape_html: false,
      filename: 'app/views/pages/show.html.hamli',
      format: :xhtml,
      rails: true,
      remove_whitespace: true,
      save_buffer: true,
      use_html_safe: false
    }
  end

  def tilt_integration_options
    {
      default_encoding: 'UTF-8',
      mime_type: 'text/html',
      outvar: '_out',
      scope_class: Object
    }
  end

  describe 'option names' do
    it 'warns about a misspelled option name without changing the compiled result' do
      compiled = nil
      expect do
        compiled = described_class.compile('%p= "<x>"', escape_hmtl: false)
      end.to output("Hamli: ignoring unknown or unsupported options: :escape_hmtl\n").to_stderr
      expect(Object.new.instance_eval(compiled)).to eq("<p>&lt;x&gt;</p>\n")
    end

    it 'warns about unsupported Haml option names without showing their values' do
      expect do
        described_class.compile('%p hi', generator: 'secret-generator', preamble: 'secret-preamble', streaming: true)
      end.to output("Hamli: ignoring unknown or unsupported options: :generator, :preamble, :streaming\n").to_stderr
    end

    it 'warns about an option name given as a string' do
      expect do
        described_class.compile('%p hi', **{ 'escape_html' => false })
      end.to output(%(Hamli: ignoring unknown or unsupported options: "escape_html"\n)).to_stderr
    end

    it 'does not warn about supported option names' do
      expect do
        described_class.compile('%p hi', **supported_options)
      end.not_to output.to_stderr
    end
  end

  describe 'through Tilt' do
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
