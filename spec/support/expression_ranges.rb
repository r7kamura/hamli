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
    expressions = []
    case node
    when Hamli::Experimental::ControlNode, Hamli::Experimental::OutputNode
      expressions << node.location.slice
    when Hamli::Experimental::TextNode
      return []
    end
    expressions + node.children.flat_map { |child| prototype(child) }
  end
end
