# frozen_string_literal: true

require 'haml'
require 'hamli/tilt'

RSpec.describe Hamli::FilterCompiler do
  [
    ":markdown\n  # Haml",
    ":markdown\n  First paragraph\n\n  Another **paragraph**",
    ':markdown',
    ":markdown\n  # Haml\n  Yet another haml implementation",
    <<~'HAML',
      - project = '<Haml>'
      :markdown
        # #{project}
        #{'<&>'}
        Yet another haml implementation
    HAML
    ":markdown\n  \\\#{1} \#{1}",
    ":markdown\n  \#{1 +\n    2}",
    ":markdown\n  First\n\n  \#{__LINE__}",
    "%section\n  :markdown\n    # Title\n\n    Text\n  %hr"
  ].each do |source|
    it "matches Haml for #{source.inspect}" do
      expect(Hamli::Template.new { source }.render).to eq(Haml::Template.new { source }.render)
    end
  end

  it 'converts the interpolated body on each render' do
    template = Hamli::Template.new { ":markdown\n  Hello, \#{name}!" }

    expect(template.render(Object.new, name: '**Ruby**')).to eq("<p>Hello, <strong>Ruby</strong>!</p>\n\n")
    expect(template.render(Object.new, name: 'Haml')).to eq("<p>Hello, Haml!</p>\n\n")
  end

  it 'names the optional gems when no Markdown engine is available' do
    allow(Tilt).to receive(:[]).with('t.markdown').and_raise(LoadError)

    expect { Hamli.compile(':markdown') }.to raise_error(LoadError, /tilt and redcarpet/)
  end
end
