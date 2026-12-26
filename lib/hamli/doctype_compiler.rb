# frozen_string_literal: true

module Hamli
  class DoctypeCompiler
    HTML = {
      'strict' => ['HTML 4.01', 'html4/strict'],
      'frameset' => ['HTML 4.01 Frameset', 'html4/frameset'],
      'transitional' => ['HTML 4.01 Transitional', 'html4/loose']
    }.freeze

    XHTML = {
      'strict' => ['XHTML 1.0 Strict', 'xhtml1/DTD/xhtml1-strict'],
      'frameset' => ['XHTML 1.0 Frameset', 'xhtml1/DTD/xhtml1-frameset'],
      'transitional' => ['XHTML 1.0 Transitional', 'xhtml1/DTD/xhtml1-transitional'],
      'basic' => ['XHTML Basic 1.1', 'xhtml-basic/xhtml-basic11'],
      '1.1' => ['XHTML 1.1', 'xhtml11/DTD/xhtml11']
    }.freeze

    def self.call(node, format)
      type = node.type.to_s
      return if type.start_with?('xml') && format != :xhtml

      if type.empty? || (format != :xhtml && type.match?(/\A[\d.]+\z/))
        type = %i[html4 xhtml].include?(format) ? 'transitional' : 'html'
      end
      "#{render(type, format)}\n"
    end

    def self.render(type, format)
      return '<!DOCTYPE html>' if %w[html 5].include?(type)
      return "<?xml version='1.0' encoding='#{type.split[1] || 'utf-8'}' ?>" if type.match?(/\Axml(?:\s|\z)/)
      return '<!DOCTYPE html PUBLIC "-//W3C//DTD XHTML+RDFa 1.0//EN" "http://www.w3.org/MarkUp/DTD/xhtml-rdfa-1.dtd">' if type == 'rdfa'

      if format == :xhtml
        case type
        when 'mobile'
          return '<!DOCTYPE html PUBLIC "-//WAPFORUM//DTD XHTML Mobile 1.2//EN" "http://www.openmobilealliance.org/tech/DTD/xhtml-mobile12.dtd">'
        when 'svg'
          return '<!DOCTYPE svg PUBLIC "-//W3C//DTD SVG 1.1//EN" "http://www.w3.org/Graphics/SVG/1.1/DTD/svg11.dtd">'
        end
      end

      definitions = format == :xhtml ? XHTML : HTML
      name, path = definitions.fetch(type) { raise ArgumentError, "Invalid doctype #{type}" }
      %(<!DOCTYPE html PUBLIC "-//W3C//DTD #{name}//EN" "http://www.w3.org/TR/#{path}.dtd">)
    end
    private_class_method :render
  end
end
