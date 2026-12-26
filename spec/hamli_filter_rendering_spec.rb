# frozen_string_literal: true

require 'haml'
require_relative 'support/template_rendering'

RSpec.describe Hamli do
  include TemplateRendering

  it 'keeps adjacent JavaScript expressions separate across nested and quoted braces' do
    source = [':javascript', '  show(#{name}#{ { key: "}}}" }.fetch(:key) }#{__LINE__});', '  show(#{name});'].join("\n")
    expect(Hamli::Template.new { source }.render(Object.new, name: '<&')).to eq("<script>\n  show(<&}}}2);\n  show(<&);\n</script>\n")
  end

  ["\n", "\r\n", "\r"].each do |newline|
    it "keeps Ruby filter assignments and line numbers with #{newline.inspect}" do
      source = [':ruby', '  x = 42', '  line = __LINE__', '= x', '= line', '= __LINE__'].join(newline)
      expect(Hamli::Template.new { source }.render).to eq("42\n3\n6\n")
    end

    it "renders plain text with #{newline.inspect}" do
      expect(Hamli::Template.new { ":plain#{newline}  hello" }.render).to eq("hello\n")
    end

    it "interpolates plain text with #{newline.inspect}" do
      source = [':plain', '  hello', '  line #{__LINE__}'].join(newline)
      expect(Hamli::Template.new { source }.render).to eq("hello\nline 3\n\n")
    end

    it "keeps line numbers inside and after multiline plain interpolation with #{newline.inspect}" do
      source = [':plain', '  a#{1 +', '    __LINE__}b', '= __LINE__'].join(newline)
      expect(Hamli::Template.new { source }.render).to eq("a4b\n\n4\n")
    end

    it "keeps line numbers inside multiline Markdown interpolation with #{newline.inspect}" do
      source = [':markdown', '  hello', '  line #{1 +', '    __LINE__}'].join(newline)
      expect(Hamli::Template.new { source }.render).to eq("<p>hello\nline 5</p>\n\n")
    end
  end

  [
    ":plain\n  x\n\ny",
    ":plain\n  \#{1}\ny",
    ":plain\n  \#{1}\n\ny",
    ":plain\n  \#{1}\n\n\ny",
    ":plain\n  \#{1}\n\n",
    ":plain\r\n  \#{1}\r\n\r\ny",
    "%pre\n  :plain\n    \#{1}\n\n%p y",
    "%textarea\n  :plain\n    \#{1}\n\n%p y",
    "%p\n  :plain\n        \t \t bar\n     baz\n",
    "%p\n  :plain\n        bar\n     baz\n",
    "%p\n  :escaped\n        bar\n     baz\n",
    "%p\n\t:plain\n\t\t\t\tbar\n\t\t\tbaz\n",
    "%p\n  :plain\n        bar\n",
    "%p\n  :escaped\n    bar\n      baz\n",
    "%p\n  :plain\n\n        bar\n     baz\n",
    "%p\n  :escaped\n  \n    bar\n",
    "%p\n  :plain\n      \n        bar\n     baz\n",
    "%p\n  :plain\n        bar\n\n     baz\n",
    '%p\n  :plain\n        #{1}bar\n     #{2}baz\n',
    "%p\n  :escaped\n        bar\n     \#{'  x'}\n",
    '%p\n  :plain\n        \#{bar}\n     baz\n',
    "%pre\n  :plain\n        bar\n     baz\n",
    "%textarea\n  :escaped\n        bar\n     baz\n",
    "%p\r\n  :plain\r\n\r\n        bar\r\n     baz\r\n",
    "%div\n  %p\n    :escaped\n          bar\n       baz\n",
    ':erb',
    "- foo = 'bar'\n:erb\n  <%= foo %>",
    ":erb\n  <% if true %>\n  ok\n  <% else %>\n  ng\n  <% end %>",
    ":erb\n  <%= 'foo' +\n      'bar' %>",
    "%div\r\n  :erb\r\n    <% if true %>\r\n      ok\r\n    <% end %>\r\n\r\n  %p After",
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

  %w[cdata css erb escaped javascript markdown plain preserve].each do |name|
    {
      'a blank first line' => "%pre\n  :NAME\n\n    a\n",
      'a deeply indented body' => "%pre\n  :NAME\n        a\n        b\n",
      'a deeply indented first line' => "%pre\n  :NAME\n        a\#{1}\n     b\n",
      'an empty body' => "%pre\n  :NAME\n%b z\n",
      'an empty body followed by blank lines' => ":NAME\n\n\n%b z\n",
      'CRLF newlines' => "%pre\r\n  :NAME\r\n\r\n      a  \r\n    b  \r\n%b z\r\n",
      'trailing whitespace after an interpolation' => "%pre\n  :NAME\n    a \#{1}  \n%b z\n",
      'trailing whitespace at the end of the template' => "%pre\n  :NAME\n    a  \n    b \t",
      'trailing whitespace before another element' => "%pre\n  :NAME\n    a  \n    b  \n\n%b z\n"
    }.each do |description, template|
      it "matches Haml for the #{name} filter with #{description}" do
        source = template.sub('NAME', name)
        expect(Hamli::Template.new { source }.render).to eq(Haml::Template.new { source }.render)
      end
    end
  end

  it 'keeps line numbers after skipped blank lines' do
    source = ":preserve\n\n  \#{__LINE__}\n:javascript\n\n  \#{__LINE__}\n= __LINE__"
    expect(Hamli::Template.new { source }.render).to eq("3&#x000A;\n<script>\n  6\n</script>\n7\n")
  end

  it 'escapes static text at compile time and interpolated values at render time' do
    static = described_class.compile(":escaped\n  <&>")
    interpolated = described_class.compile(":escaped\n  \#{value}")

    expect(static).to include('&lt;&amp;&gt;')
    expect(static).not_to include('html_escape')
    expect(interpolated).to include('html_escape')
  end

  it 'keeps ERB line numbers with and without skipped blank lines' do
    lines = [":erb\n  <%= __LINE__ %>", ":erb\n\n  <%= __LINE__ %>"].map do |source|
      Hamli::Template.new { source }.render.to_i
    end
    expect(lines.last - lines.first).to eq(1)
  end

  it 'uses template locals, Haml assignments and the receiver inside ERB' do
    scope = Object.new
    scope.instance_variable_set(:@prefix, 'Hello')
    scope.define_singleton_method(:greet) { |name| "Hi #{name}" }
    source = "- name = user.upcase\n:erb\n  <p><%= greet(name) %> <%= @prefix %></p>"
    expect(Hamli::Template.new { source }.render(scope, user: 'Ada')).to eq("<p>Hi ADA Hello</p>\n\n")
  end

  it 'keeps Haml interpolation literal and escapes only the surrounding Haml expressions' do
    source = "= value\n:erb\n  \#{missing} <%= value %>\n= value"
    expect(Hamli::Template.new { source }.render(Object.new, value: '<b>')).to eq("&lt;b&gt;\n\#{missing} <b>\n\n&lt;b&gt;\n")
  end

  it 'preserves the outer buffer across consecutive ERB filters' do
    source = "%p Before\n:erb\n  <%= 1 %>\n:erb\n  <%= 2 %>\n%p After"
    template = Hamli::Template.new(outvar: '_erbout') { source }
    expect(template.render).to eq(Haml::Template.new { source }.render)
  end

  it 'names the optional gems when no ERB engine is available' do
    allow(Tilt).to receive(:[]).with('t.erb').and_raise(LoadError)

    expect { described_class.compile(':erb') }.to raise_error(LoadError, /tilt and erb/)
  end

  it 'raises ERB errors at render time, not compile time' do
    source = ":erb\n  <%= raise 'boom' %>"

    expect { described_class.compile(source) }.not_to raise_error
    expect { Hamli::Template.new { source }.render }.to raise_error(RuntimeError, 'boom')
  end

  it 'converts the interpolated body on each render' do
    template = Hamli::Template.new { ":markdown\n  Hello, \#{name}!" }

    expect(template.render(Object.new, name: '**Ruby**')).to eq("<p>Hello, <strong>Ruby</strong>!</p>\n\n")
    expect(template.render(Object.new, name: 'Haml')).to eq("<p>Hello, Haml!</p>\n\n")
  end

  it 'names the optional gems when no Markdown engine is available' do
    allow(Tilt).to receive(:[]).with('t.markdown').and_raise(LoadError)

    expect { described_class.compile(':markdown') }.to raise_error(LoadError, /tilt and redcarpet/)
  end

  it 'compiles a Markdown filter without interpolation to static HTML' do
    expect(described_class.compile(":markdown\n  # Haml")).not_to include('render_with_tilt')
  end

  it 'renders an interpolated Markdown filter at render time, not compile time' do
    allow(Tilt).to receive(:[]).with('t.markdown').and_raise(LoadError)
    compiled = described_class.compile(":markdown\n  # \#{name}")
    scope = Struct.new(:name).new('Haml')
    expect(compiled).to include('render_with_tilt')
    expect { scope.instance_eval(compiled) }.to raise_error(LoadError, /tilt and redcarpet/)
  end

  it 'compiles nested Sass to static CSS' do
    source = ":sass\n  .card\n    a\n      padding: 1px + 2px"

    expect(described_class.compile(source)).not_to include('render_with_tilt')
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

    expect { described_class.compile(':sass') }.to raise_error(LoadError, /tilt.*sass-embedded.*:sass/)
  end

  describe 'CoffeeScript' do
    %w[coffee coffeescript].each do |name|
      context "with :#{name}" do
        [
          ":#{name}\n  foo = ->\n    alert('hello')",
          ":#{name}\n  foo = ->\n    alert(\"\#{'<&>'}\")",
          ":#{name}\n  alert \"\\\#{name}\"",
          ":#{name}\n  jQuery ($) ->\n    console.log('\#{__LINE__}')\n    console.log('\#{__LINE__}')\n= __LINE__"
        ].each do |source|
          it "matches Haml for #{source.inspect}" do
            expect(Hamli::Template.new { source }.render).to eq(Haml::Template.new { source }.render)
          end
        end

        it 'interpolates unescaped values at render time and preserves line numbers' do
          source = "%div\n  :#{name}\n    alert '\#{value}:\#{__LINE__}'\n= __LINE__"
          template = Hamli::Template.new { source }

          %w[<&> hello].each do |value|
            expect(template.render(Object.new, value:)).to eq("<div>\n<script>\n  (function() {\n    alert('#{value}:3');\n  \n  }).call(this);\n</script>\n</div>\n4\n")
          end
        end

        it 'names the optional gems when CoffeeScript is missing' do
          allow(Tilt).to receive(:[]).with('t.coffee').and_raise(LoadError)

          expect { described_class.compile(":#{name}") }.to raise_error(LoadError, /tilt and coffee-script/)
        end
      end
    end

    it 'suggests a JavaScript runtime when ExecJS cannot find one' do
      require 'coffee_script'
      allow(CoffeeScript).to receive(:compile).and_raise(ExecJS::RuntimeUnavailable)

      expect { described_class.compile(':coffee') }.to raise_error(LoadError, /Node.js/)
    end
  end

  describe 'indentation and interpolation' do
    it 'keeps extra indentation in a second JavaScript filter inside a template literal' do
      source = ":javascript\n void 0;\n:javascript\n   const text = `a\n   b`;"

      expect(render(source)).to eq("<script>\n  void 0;\n</script>\n<script>\n    const text = `a\n    b`;\n</script>\n")
    end

    it 'removes the enclosing tag and filter indentation from nested JavaScript' do
      source = "%div\n  :javascript\n    if (ok) {\n      run();\n    }"

      expect(render(source)).to eq("<div>\n<script>\n  if (ok) {\n    run();\n  }\n</script>\n</div>\n")
    end

    it 'renders a multiline JavaScript interpolation' do
      source = ":javascript\n  x = \#{[1,\n    2].size};\n"

      expect(render(source)).to eq("<script>\n  x = 2;\n</script>\n")
    end

    it 'keeps indentation and blank lines around multiline interpolations with CRLF' do
      source = ":javascript\r\n  if (ok) {\r\n    log(\"名前\", \#{[1,\r\n      2].size}, \#{3});\r\n\r\n  }"

      expect(render(source)).to eq("<script>\n  if (ok) {\n    log(\"名前\", 2, 3);\n  \n  }\n</script>\n")
    end

    it 'escapes both literals and multiline expressions in an escaped filter' do
      source = ":escaped\n  <\#{[1,\n    2].join('&')}>"

      expect(render(source)).to eq("&lt;1&amp;2&gt;\n")
    end

    it 'interpolates only the unescaped occurrence of the same expression' do
      source = <<~'HAML'
        :plain
          \#{1} #{1}
      HAML

      expect(render(source)).to eq("\#{1} 1\n\n")
    end
  end

  describe 'line breaks' do
    it 'renders an empty plain filter as a newline' do
      expect(render(':plain')).to eq("\n")
    end

    it 'keeps the newline before a multiline expression after an empty plain filter' do
      expect(render(<<~HAML)).to eq("\nBar\n")
        :plain
        = { :a => "Bar",      |
            :b => "Baz" }[:a] |
      HAML
    end

    it 'keeps a blank line between preformatted lines around an empty plain filter' do
      expect(render("%pre\n  Foo\n  :plain\n  Bar")).to eq("<pre>Foo\n\nBar</pre>\n")
    end

    it 'keeps source lines across a Ruby filter' do
      expect(render(":ruby\n  line = __LINE__\n= line\n= __LINE__")).to eq("2\n4\n")
    end
  end
end
