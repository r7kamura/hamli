# frozen_string_literal: true

require 'haml'
require 'hamli/tilt'

RSpec.describe Hamli::FilterCompiler do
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

        expect { Hamli.compile(":#{name}") }.to raise_error(LoadError, /tilt and coffee-script/)
      end
    end
  end

  it 'suggests a JavaScript runtime when ExecJS cannot find one' do
    require 'coffee_script'
    allow(CoffeeScript).to receive(:compile).and_raise(ExecJS::RuntimeUnavailable)

    expect { Hamli.compile(':coffee') }.to raise_error(LoadError, /Node.js/)
  end
end
