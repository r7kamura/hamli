# frozen_string_literal: true

require_relative 'hamli/version'

module Hamli
  autoload :AttributeCompiler, 'hamli/attribute_compiler'
  autoload :AttributeParser, 'hamli/attribute_parser'
  autoload :AttributeRenderer, 'hamli/attribute_renderer'
  autoload :AttributesGroupNode, 'hamli/attributes_group_node'
  autoload :ClassNode, 'hamli/class_node'
  autoload :Compiler, 'hamli/compiler'
  autoload :CompilerSource, 'hamli/compiler_source'
  autoload :ContainerNode, 'hamli/container_node'
  autoload :ControlNode, 'hamli/control_node'
  autoload :Diagnostic, 'hamli/diagnostic'
  autoload :DoctypeCompiler, 'hamli/doctype_compiler'
  autoload :DoctypeNode, 'hamli/doctype_node'
  autoload :Document, 'hamli/document'
  autoload :FilterCompiler, 'hamli/filter_compiler'
  autoload :FilterNode, 'hamli/filter_node'
  autoload :Generator, 'hamli/generator'
  autoload :HamlCommentNode, 'hamli/haml_comment_node'
  autoload :HashAttributesNode, 'hamli/hash_attributes_node'
  autoload :Helpers, 'hamli/helpers'
  autoload :HtmlAttributeNode, 'hamli/html_attribute_node'
  autoload :HtmlAttributesNode, 'hamli/html_attributes_node'
  autoload :HtmlCommentHeader, 'hamli/html_comment_header'
  autoload :HtmlCommentNode, 'hamli/html_comment_node'
  autoload :IdNode, 'hamli/id_node'
  autoload :InterpolatedStringNode, 'hamli/interpolated_string_node'
  autoload :InterpolatedTextNode, 'hamli/interpolated_text_node'
  autoload :Indentation, 'hamli/indentation'
  autoload :InterpolationNode, 'hamli/interpolation_node'
  autoload :Interpolations, 'hamli/interpolations'
  autoload :Literal, 'hamli/literal'
  autoload :Location, 'hamli/location'
  autoload :Node, 'hamli/node'
  autoload :ObjectReferenceNode, 'hamli/object_reference_node'
  autoload :OriginalOffsetMap, 'hamli/original_offset_map'
  autoload :OriginalSource, 'hamli/original_source'
  autoload :OutputNode, 'hamli/output_node'
  autoload :ParseResult, 'hamli/parse_result'
  autoload :Parser, 'hamli/parser'
  autoload :PipeContinuations, 'hamli/pipe_continuations'
  autoload :Preserver, 'hamli/preserver'
  autoload :RailsHelpers, 'hamli/rails_helpers'
  autoload :RubyExpressionNode, 'hamli/ruby_expression_node'
  autoload :RubyScanner, 'hamli/ruby_scanner'
  autoload :SafeHtmlEscaper, 'hamli/safe_html_escaper'
  autoload :Scanner, 'hamli/scanner'
  autoload :ScriptNode, 'hamli/script_node'
  autoload :ShorthandAttributeNode, 'hamli/shorthand_attribute_node'
  autoload :Source, 'hamli/source'
  autoload :StringNode, 'hamli/string_node'
  autoload :TagNode, 'hamli/tag_node'
  autoload :TemplateError, 'hamli/template_error'
  autoload :TextNode, 'hamli/text_node'
  autoload :UnsupportedFeatureError, 'hamli/unsupported_feature_error'

  private_constant(
    :AttributeCompiler,
    :AttributeParser,
    :Compiler,
    :CompilerSource,
    :DoctypeCompiler,
    :Generator,
    :Helpers,
    :HtmlCommentHeader,
    :Indentation,
    :Interpolations,
    :Literal,
    :OriginalOffsetMap,
    :OriginalSource,
    :Parser,
    :PipeContinuations,
    :RailsHelpers,
    :RubyScanner,
    :Scanner
  )

  def self.compile(source, **options)
    Compiler.new(options).call(source)
  end

  def self.parse(text)
    Parser.new(text).parse
  end
end

require_relative 'hamli/railtie' if defined?(Rails::Railtie)
