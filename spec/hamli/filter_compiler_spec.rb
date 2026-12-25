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

  it 'compiles nested Sass to static CSS' do
    source = ":sass\n  .card\n    a\n      padding: 1px + 2px"

    expect(Hamli.compile(source)).not_to include('render_with_tilt')
    expect(Hamli::Template.new { source }.render).to eq("<style>\n  .card a {\n    padding: 3px; }\n</style>\n")
  end

  it 'renders unescaped Ruby expressions in indented Sass' do
    source = ":sass\n  .card\n    content: \"\#{value}\""

    expect(Hamli::Template.new { source }.render(Object.new, value: '<&>'))
      .to eq("<style>\n  .card {\n    content: \"<&>\"; }\n</style>\n")
  end

  it 'keeps style and sibling newlines around nested SCSS' do
    source = "%head\r\n  :scss\r\n    $size: 3px;\r\n    a { padding: $size; }\r\n%p next"

    expect(Hamli::Template.new { source }.render).to eq("<head>\n<style>\n  a {\n    padding: 3px; }\n</style>\n</head>\n<p>next</p>\n")
  end

  it 'evaluates SCSS expressions on every render' do
    template = Hamli::Template.new { ":scss\n  .\#{name} { padding: \#{size}px; }" }

    expect(template.render(Object.new, name: 'a', size: 1)).to eq("<style>\n  .a {\n    padding: 1px; }\n</style>\n")
    expect(template.render(Object.new, name: 'b', size: 2)).to eq("<style>\n  .b {\n    padding: 2px; }\n</style>\n")
  end

  it 'names the optional dependencies when Tilt cannot load Sass' do
    allow(Tilt).to receive(:[]).with('t.sass').and_raise(LoadError)

    expect { Hamli.compile(':sass') }.to raise_error(LoadError, /tilt.*sass-embedded.*:sass/)
  end
end
