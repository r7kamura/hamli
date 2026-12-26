# frozen_string_literal: true

require 'action_view'
require 'action_view/testing/resolvers'
require 'haml'
require 'haml/rails_template'
require 'hamli/rails'
require 'hamli/tilt'
require 'fileutils'
require 'tmpdir'
require 'json'
require 'open3'

ActionView::Template.register_template_handler(:reference_haml, Haml::RailsTemplate.new)

RSpec.describe Hamli do
  describe 'Action View' do
    def render(source, type: :haml)
      ActionView::Base.with_empty_template_cache.empty.render(inline: source, type:)
    end

    it 'renders an empty template without adding a newline' do
      expect(render('')).to eq('')
    end

    def render_partial
      resolver = ActionView::FixtureResolver.new('items/_name.html.haml' => '%b{title: @name}= prefix + @name')
      view = ActionView::Base.with_empty_template_cache.with_view_paths([resolver])
      view.assign(name: 'A&B')
      view.render(inline: '= render "items/name", prefix: "+"', type: :haml)
    end

    it 'renders a partial with the current instance variable and a local' do
      body = render_partial

      expect(body).to eq(%(<b title="A&amp;B">+A&amp;B</b>\n\n))
      expect(body).to be_html_safe
      expect(body.encoding).to eq(Encoding.default_external)
    end

    it 'escapes safe attribute values even when supplied through a hash' do
      source = <<~HAML
        - label = %q('"&).html_safe
        - attributes = { title: label }
        %input{title: label, disabled: true, checked: false}
        %input{attributes}
      HAML

      expect(render(source)).to eq(render(source, type: :reference_haml))
    end

    it 'respects the HTML safety of the string returned by to_s' do
      values = ['<em>', '<em>'.html_safe].map { |value| instance_double(Object, to_s: value) }
      view = ActionView::Base.with_empty_template_cache.empty
      body = view.render(inline: "- values.each do |value|\n  %p= value", type: :haml, locals: { values: })

      expect(body).to eq("<p>&lt;em&gt;</p>\n<p><em></p>\n")
    end

    it 'allows TagHelper to be used outside a view' do
      helper = Object.new.extend(ActionView::Helpers::TagHelper)

      expect(helper.content_tag(:span, '<')).to eq('<span>&lt;</span>')
    end

    def index_digest(card_source)
      resolver = ActionView::FixtureResolver.new(
        'posts/index.html.haml' => '= render "posts/card"',
        'posts/_card.html.haml' => card_source
      )
      finder = ActionView::LookupContext.new([resolver])
      allow(finder).to receive(:digest_cache).and_return({})

      ActionView::Digestor.digest(name: 'posts/index', format: :html, finder:)
    end

    it 'changes the parent digest when only the rendered partial changes' do
      expect(index_digest('%p new')).not_to eq(index_digest('%p old'))
    end

    context 'with escaped values' do
      let(:source) do
        <<~'HAML'
          - values.each do |value|
            %p= value.call
            %p a#{value.call}b
          - content_for :side do
            - values.reverse_each do |value|
              %b= value.call
        HAML
      end

      def render_values(type)
        calls = []
        values = [nil, 'plain', '<b>&</b>'.html_safe, %q(<&"'), 1].map { |value| -> { value.tap { calls << value } } }
        view = ActionView::Base.with_empty_template_cache.empty
        body = view.render(inline: source, type:, locals: { values: })
        side = view.content_for(:side)
        [body, body.html_safe?, side, side.html_safe?, calls]
      end

      it 'keeps output, HTML safety and evaluation order like Haml' do
        expect(render_values(:haml)).to eq(render_values(:reference_haml))
      end

      it 'evaluates each expression once' do
        expect(render_values(:haml).last.size).to eq(15)
      end
    end

    context 'with nested captures' do
      let(:view) do
        ActionView::Base.with_empty_template_cache.empty
      end

      let(:safe_source) do
        <<~'HAML'
          - content_for :side do
            = link_to '/' do
              = "A#{'<b>'.html_safe}#{'&'}"
          %p main
        HAML
      end

      let(:raising_source) do
        <<~HAML
          - begin
            - content_for :side do
              = link_to '/' do
                partial
                - raise
          - rescue
            recovered
          %p after
        HAML
      end

      it 'keeps captured safe HTML in content_for' do
        expect(view.render(inline: safe_source, type: :haml)).to eq("<p>main</p>\n")
        expect(view.content_for(:side)).to eq(%(<a href="/">A<b>&amp;\n</a>))
      end

      it 'returns to the parent buffer after a nested capture raises' do
        parent = view.output_buffer

        expect(view.render(inline: raising_source, type: :haml)).to eq("recovered\n<p>after</p>\n")
        expect(view.content_for(:side)).to be_nil
        expect(view.output_buffer).to equal(parent)
      end
    end

    %w[!~ &~ ~].each do |operator|
      it "renders #{operator} blocks with safe HTML like Haml" do
        source = "#{operator} content_tag :div do\n  %pre\n    A\n    B\n  %textarea\n    C\n    D\n  = '<&'"

        expect(render(source)).to eq(render(source, type: :reference_haml))
      end
    end

    it 'keeps html_safe values passed to &= unescaped' do
      expect(render("&= '<b>&</b>'.html_safe")).to eq("<b>&</b>\n")
    end

    it 'escapes plain values passed to &=' do
      expect(render("&= '<b>&</b>'")).to eq("&lt;b&gt;&amp;&lt;/b&gt;\n")
    end

    it 'does not escape the body of a link_to block again' do
      expect(render(<<~HAML.chomp)).to eq(%(<a href="/x"><b>hi</b>\n</a>))
        = link_to '/x' do
          %b hi
      HAML
    end

    {
      'after an assignment' => '  - x = 1',
      'after plain text' => '  before',
      'after a static tag' => '  %u ok',
      'at the start of the block' => nil
    }.each do |position, prefix|
      { 'CRLF' => "\r\n", 'LF' => "\n" }.each do |ending, newline|
        it "matches Haml when an attribute raises #{position} with #{ending}" do
          source = ['= content_tag :b do', prefix, '  %i{x: raise}', '- rescue', '  recovered'].compact.join(newline)

          expect(render(source)).to eq(render(source, type: :reference_haml))
        end
      end
    end

    {
      'a block containing a tag' => "= link_to '/x' do\n  %b hi",
      'a block containing escaped output' => "= content_tag :p do\n  = '<'",
      'a block that calls concat inside an attribute' => "= content_tag :b do\n  %i{x: (concat 'C'; 'v')}",
      'a block that rescues a failing attribute splat' => "= content_tag :b do\n  %i{**raise}\n- rescue\n  recovered",
      'a block with a parameter' => "= form_with url: '/x', authenticity_token: false do |form|\n  = form.text_field :name\n  %b hi",
      'a block with branches' => "= content_tag :p do\n  - if true\n    %b yes\n  - else\n    %b no",
      'nested blocks' => "%div\n  = content_tag :p do\n    = link_to '/x' do\n      %b hi\n  %i after"
    }.each do |description, source|
      it "renders #{description} like Haml" do
        expect(render(source)).to eq(render(source, type: :reference_haml))
      end
    end

    def bad_template_error
      Dir.mktmpdir do |directory|
        FileUtils.mkdir_p(File.join(directory, 'pages'))
        path = File.join(directory, 'pages/bad.html.haml')
        File.write(path, "%div\n  %p\n %b")
        lookup_context = ActionView::LookupContext.new([directory])
        view = ActionView::Base.with_empty_template_cache.new(lookup_context, {}, nil)
        begin
          view.render(template: 'pages/bad')
        rescue ActionView::Template::Error => e
          return [path, e, e.annotated_source_code]
        end
      end
    end

    it 'reports a syntax error with the template filename and line once' do
      path, error, annotated_source_code = bad_template_error
      expect(error.message).to eq("#{path}:3: unexpected indentation")
      expect(error.message.scan(path).size).to eq(1)
      expect(error).to have_attributes(file_name: path, line_number: '3')
      expect(annotated_source_code.join).to include('3:  %b')
    end

    it 'keeps the Hamli syntax error as the cause' do
      path, error, = bad_template_error
      expect(error.cause).to be_a(Hamli::TemplateError)
      expect(error.cause).to have_attributes(filename: path, line: 3, location: have_attributes(start_line: 3))
    end

    it 'evaluates attributes and interpolations once in order in Rails' do
      calls = []
      tick = ->(value) { (calls << value).last }
      source = '%p{a: tick.call(1), b: tick.call(2)}= "#{tick.call(3)}<#{tick.call(4)}"'

      expect(ActionView::Base.with_empty_template_cache.empty.render(inline: source, type: :haml, locals: { tick: })).to eq(%(<p a="1" b="2">3&lt;4</p>\n))
      expect(calls).to eq([1, 2, 3, 4])
    end

    def xml_feed_source
      <<~HAML
        !!! XML
        %feed
          %link{href: 'https://example.test/', rel: 'alternate'}/
          %input{disabled: true}
      HAML
    end

    def html_sample_source
      <<~HAML
        %p hi
        %br
        %input{disabled: true}
      HAML
    end

    def render_template_file(filename, source, formats:, handler:)
      previous_handler = ActionView::Template.handler_for_extension(:haml)
      ActionView::Template.register_template_handler(:haml, handler)
      Dir.mktmpdir do |directory|
        path = File.join(directory, filename)
        FileUtils.mkdir_p(File.dirname(path))
        File.write(path, source)
        lookup_context = ActionView::LookupContext.new([directory])
        view = ActionView::Base.with_empty_template_cache.new(lookup_context, {}, nil)
        view.render(template: filename.sub(/\.haml\z/, '').sub(/\.[^.]+\z/, ''), formats:)
      end
    ensure
      ActionView::Template.register_template_handler(:haml, previous_handler)
    end

    def rendered_xml_feed(handler)
      render_template_file('feeds/show.xml.haml', xml_feed_source, formats: [:xml], handler:)
    end

    def rendered_html_page(handler)
      render_template_file('pages/show.html.haml', html_sample_source, formats: [:html], handler:)
    end

    context 'when the template type is text/xml' do
      before do
        allow_any_instance_of(ActionView::Template).to receive(:type) do |template|
          'text/xml' if template.format == :xml
        end
      end

      it 'renders XML templates like Haml' do
        expect(rendered_xml_feed(Hamli::RailsTemplateHandler.new)).to eq(rendered_xml_feed(Haml::RailsTemplate.new))
      end

      it 'renders XML declarations, self-closing tags and boolean attributes' do
        expect(rendered_xml_feed(Hamli::RailsTemplateHandler.new)).to include(
          "<?xml version='1.0' encoding='utf-8' ?>",
          '<link href="https://example.test/" rel="alternate" />',
          '<input disabled="disabled" />'
        )
      end

      it 'keeps HTML format for HTML templates' do
        expect(rendered_html_page(Hamli::RailsTemplateHandler.new)).to eq(rendered_html_page(Haml::RailsTemplate.new))
        expect(rendered_html_page(Hamli::RailsTemplateHandler.new)).to eq("<p>hi</p>\n<br>\n<input disabled>\n")
      end

      it 'renders templates without a type' do
        body = render_template_file('pages/show.haml', html_sample_source, formats: [], handler: Hamli::RailsTemplateHandler.new)

        expect(body).to eq("<p>hi</p>\n<br>\n<input disabled>\n")
      end
    end

    it 'renders HTML templates without changing the default format' do
      expect(render(html_sample_source)).to eq(render(html_sample_source, type: :reference_haml))
      expect(render(html_sample_source)).to eq("<p>hi</p>\n<br>\n<input disabled>\n")
    end

    it 'renders templates that do not expose a type' do
      template = Struct.new(:identifier, :source).new('pages/show.haml', html_sample_source)
      compiled = Hamli::RailsTemplateHandler.new.call(template)

      expect(compiled).to include('<input disabled>')
      expect(compiled).not_to include('disabled="disabled"')
    end
  end

  describe 'output buffer' do
    def render_rails(source, **locals)
      buffer = +''
      buffer.define_singleton_method(:safe_concat) { |value| self << value }
      expect(Hamli::Template.new(rails: true) { source }.render(Object.new, output_buffer: buffer, **locals)).to be(buffer)
      buffer
    end

    it 'writes escaped text to the Rails output buffer' do
      expect(render_rails('%p= name', name: '<&')).to eq("<p>&lt;&amp;</p>\n")
    end

    it 'preserves safe HTML in Rails string interpolation' do
      expect(render_rails('%p= "#{html}"', html: '<b>&amp;</b>'.html_safe)).to eq("<p><b>&amp;</b></p>\n")
    end

    it 'escapes plain text alongside safe HTML in Rails string interpolation' do
      source = '%p= "<#{html.to_s} & #{text}>"'

      expect(render_rails(source, html: '<b>&amp;</b>'.html_safe, text: '<&')).to eq("<p>&lt;<b>&amp;</b> &amp; &lt;&amp;&gt;</p>\n")
    end

    it 'preserves safe HTML in nested Rails interpolation' do
      expect(render_rails('#{"#{html}"}', html: '&lt;'.html_safe)).to eq("&lt;\n")
    end

    it 'escapes literal and plain text alongside safe HTML in nested Rails interpolation' do
      source = '%p #{"<#{html}#{text}"}'

      expect(render_rails(source, html: '&lt;'.html_safe, text: '&lt;')).to eq("<p>&lt;&lt;&amp;lt;</p>\n")
    end

    it 'evaluates each expression once in order when merging dynamic attributes' do
      calls = []
      source = %q(%a(title='#{tick.call(1)} #{tick.call(2)}'){**attrs})
      tick = ->(value) { (calls << value).last }

      expect(render_rails(source, attrs: {}, tick:)).to eq(%(<a title="1 2"></a>\n))
      expect(calls).to eq([1, 2])
    end
  end

  describe 'helpers' do
    def probe(*integrations)
      program = <<~'RUBY'
        require 'action_view'
        require 'json'
        ARGV.each { |integration| require integration }
        view = ActionView::Base.with_empty_template_cache.empty
        source = <<~'HAML'
          - badge = capture_haml do
            %b
              %i saved
          %div= badge
          = find_and_preserve("<pre>a\nb</pre>", [])
          = find_and_preserve("<pre>a\nb</pre>")
          = preserve("a\nb")
          = preserve do
            %p A
            %p B
          = find_and_preserve("<code>a\nb</code>")
          = find_and_preserve("<i>a\nb</i>", ["i"])
          = find_and_preserve do
            %pre A
          = find_and_preserve(["b"]) do
            %b B
          = capture_haml do
            %em C
          = capture_haml("D") do |value|
            %em= value
          = surround("<", ">") do
            %i E
          = surround("*") do
            %i F
          = surround("<b>".html_safe, "</b>".html_safe) do
            %i G
          = precede("<") do
            %i H
          = succeed(">") do
            %i I
        HAML

        def attempt
          yield.to_s
        rescue StandardError => e
          "#{e.class}: #{e.message}"
        end

        result = {
          'owners' => %i[capture_haml find_and_preserve precede preserve succeed surround].to_h do |name|
            [name.to_s, view.method(name).owner.to_s]
          end,
          'handler' => ActionView::Template.handler_for_extension(:haml).class.name,
          'rendered' => view.render(inline: source, type: :haml),
          'erb' => view.render(inline: "<% concat 'ok' %><% part = capture do %>\n  x\n  <% end %><%= part %><%= defined?(flatten) %>"),
          'direct' => {
            'capture_haml_argument' => attempt { view.capture_haml('D') { |value| value } },
            'capture_keyword_argument' => attempt { view.capture(key: 'v') { |key:| key } },
            'capture_haml_keyword_argument' => attempt { view.capture_haml(key: 'v') { |key:| key } },
            'find_and_preserve_uppercase_tag' => attempt { view.find_and_preserve("<PRE>a\nb</PRE>") },
            'find_and_preserve_custom_tag' => attempt { view.find_and_preserve("<i>a\nb</i>", ['i']) }
          }
        }
        print JSON.generate(result)
      RUBY
      output, error, status = Open3.capture3(RbConfig.ruby, '-Ilib', '-e', program, *integrations)
      expect(status).to be_success, error
      JSON.parse(output)
    end

    it 'renders like Haml without loading its helpers' do
      expect(probe('hamli/rails')['rendered']).to eq(probe('haml/rails_template')['rendered'])
    end

    it 'keeps ERB capture indentation and concat behavior without exposing flatten after rendering Haml' do
      expect(probe('hamli/rails')['erb']).to eq("ok\n  x\n  ")
    end

    it 'provides its own helpers when Haml is not loaded' do
      result = probe('hamli/rails')

      expect(result['owners'].values.uniq).to eq(['Hamli::RailsHelpers'])
      expect(result['handler']).to eq('Hamli::RailsTemplateHandler')
      expect(result['direct']['capture_haml_keyword_argument']).to eq(result['direct']['capture_keyword_argument'])
    end

    def expect_haml_helpers_to_take_precedence(integrations)
      result = probe(*integrations)
      haml_result = probe('haml/rails_template')
      expected_handler = integrations.last == 'hamli/rails' ? 'Hamli::RailsTemplateHandler' : 'Haml::RailsTemplate'

      expect(result['owners'].values.uniq).to eq(['Haml::RailsHelpers'])
      expect(result['handler']).to eq(expected_handler)
      expect(result['rendered']).to eq(haml_result['rendered'])
      expect(result['direct']).to eq(haml_result['direct'])
    end

    [%w[haml/rails_template hamli/rails], %w[hamli/rails haml/rails_template]].each do |integrations|
      it "keeps Haml's helpers when loaded as #{integrations.join(' then ')}" do
        expect_haml_helpers_to_take_precedence(integrations)
      end
    end
  end

  describe 'Rails preserve' do
    def preserve_probe
      program = <<~'RUBY'
        require 'action_view'
        require 'json'
        require 'hamli/rails'

        view = ActionView::Base.with_empty_template_cache.empty

        def snapshot(value)
          { 'body' => value.to_s, 'html_safe' => value.html_safe? }
        end

        def render_preserve(view, source, **locals)
          snapshot(view.render(inline: source, type: :haml, locals:))
        end

        plain = "<b>A&B</b>\nnext"
        safe = "<b>A&amp;B</b>\nnext".html_safe
        result = {
          'owner' => view.method(:preserve).owner.to_s,
          'plain_helper' => snapshot(view.preserve(plain)),
          'plain_render' => render_preserve(view, '= preserve(value)', value: plain),
          'safe_helper' => snapshot(view.preserve(safe)),
          'safe_render' => render_preserve(view, '= preserve(value)', value: safe),
          'block_escaped' => render_preserve(view, "= preserve do\n  %b= value", value: plain),
          'block_literal' => render_preserve(view, "= preserve do\n  <b>A&amp;B</b>\n  next"),
          'nil_helper' => snapshot(view.preserve(nil)),
          'empty_helper' => snapshot(view.preserve('')),
          'nil_render' => render_preserve(view, '= preserve(value)', value: nil),
          'empty_render' => render_preserve(view, '= preserve(value)', value: '')
        }
        print JSON.generate(result)
      RUBY
      output, error, status = Open3.capture3(RbConfig.ruby, '-Ilib', '-e', program)
      expect(status).to be_success, error
      JSON.parse(output)
    end

    let(:result) do
      preserve_probe
    end

    it 'uses Hamli helpers in the isolated Action View process' do
      expect(result['owner']).to eq('Hamli::RailsHelpers')
    end

    it 'escapes tags and ampersands in a rendered plain string' do
      expect(result['plain_render']).to eq('body' => "&lt;b&gt;A&amp;B&lt;/b&gt;&#x000A;next\n", 'html_safe' => true)
    end

    it 'returns html-safe escaped output for a plain string' do
      expect(result['plain_helper']).to eq('body' => '&lt;b&gt;A&amp;B&lt;/b&gt;&#x000A;next', 'html_safe' => true)
    end

    it 'keeps newline character references after escaping a plain string' do
      expect(result['plain_render']['body']).to include('&#x000A;')
      expect(result['plain_render']['body']).not_to include('&amp;#x000A;')
    end

    it 'keeps rendered safe HTML and converts newlines to character references' do
      expect(result['safe_render']).to eq('body' => "<b>A&amp;B</b>&#x000A;next\n", 'html_safe' => true)
    end

    it 'returns html-safe output for a safe HTML string' do
      expect(result['safe_helper']).to eq('body' => '<b>A&amp;B</b>&#x000A;next', 'html_safe' => true)
    end

    it 'keeps escaped HTML produced inside a block' do
      expect(result['block_escaped']).to eq(
        'body' => '<b>&lt;b&gt;A&amp;B&lt;/b&gt;&#x000A;next</b>',
        'html_safe' => true
      )
    end

    it 'keeps literal HTML captured from a block' do
      expect(result['block_literal']).to eq(
        'body' => '<b>A&amp;B</b>&#x000A;next',
        'html_safe' => true
      )
    end

    it 'renders nil and an empty string as an empty html-safe result' do
      expect(result['nil_helper']).to eq('body' => '', 'html_safe' => true)
      expect(result['empty_helper']).to eq('body' => '', 'html_safe' => true)
      expect(result['nil_render']).to eq('body' => "\n", 'html_safe' => true)
      expect(result['empty_render']).to eq('body' => "\n", 'html_safe' => true)
    end
  end
end
