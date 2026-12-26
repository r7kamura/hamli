# frozen_string_literal: true

module TreeDump
  def dump_tree(node, indentation = '')
    type = node.class.name.delete_prefix('Hamli::').delete_suffix('Node')
    label = tree_label(node)
    line = label ? "#{type} #{label.inspect}" : type

    children = node.each_child.map { |child| dump_tree(child, "#{indentation}  ") }
    "#{indentation}#{line}\n#{children.join}"
  end

  private

  def tree_label(node)
    case node
    when Hamli::Document then nil
    when Hamli::TagNode, Hamli::FilterNode, Hamli::HtmlAttributeNode then node.name
    when Hamli::ScriptNode then "#{node.operator} #{node.ruby_source}"
    else node.slice
    end
  end
end
