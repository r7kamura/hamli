# frozen_string_literal: true

module ExpressionRanges
  module_function

  def haml(node)
    value = node.value
    code = case node.type
           when :script, :silent_script then value[:text]
           when :tag then value[:value] if value[:parse]
           end
    [code&.strip].compact + node.children.flat_map { |child| haml(child) }
  end

  def hamli(node, source)
    return [] unless node.is_a?(Array)

    expressions = []
    if node.first(2) == %i[hamli position]
      _, _, start, finish, inner = node
      expressions << source[start...finish] if %i[control output].include?(inner[1])
    end
    expressions + node.flat_map { |child| hamli(child, source) }
  end

  def prototype(node)
    node.each_descendant.filter_map do |child|
      case child
      when Hamli::ScriptNode then child.ruby_source
      when Hamli::InterpolatedTextNode then interpolated_string(child)
      end
    end
  end

  # Haml represents interpolated text as a Ruby string literal. Reconstruct
  # that representation from Hamli's expression ranges for comparison only.
  def interpolated_string(node)
    offset = node.location.start_offset
    text = node.location.source.text
    result = +'"'
    node.children.each do |expression|
      result << literal(text.byteslice(offset...expression.location.start_offset), before_expression: true)
      result << expression.slice
      offset = expression.location.end_offset
    end
    result << literal(text.byteslice(offset...node.location.end_offset)) << '"'
  end

  def literal(text, before_expression: false)
    quoted = text.dump[1...-1].gsub(/\\+(?=#\{)/) { |slashes| '\\' * (slashes.size / 2) }
    return quoted unless before_expression

    quoted.sub(/\\+\z/) { |slashes| '\\' * (slashes.size / 2) }
  end
end
