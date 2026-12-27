# frozen_string_literal: true

require 'test_helper'
require 'flattery/toolbar'

class ToolbarTest < FlatteryTest
  TOOLS = {
    'Unfold Tool' => Flattery::UnfoldTool,
    'Reunite Tool' => Flattery::ReuniteTool,
    'Tab Tool' => Flattery::TabTool
  }.freeze

  def test_the_buttons_are_in_order
    assert_equal ['Index Edges', *TOOLS.keys, 'SVG Export'], commands.map(&:name)
  end

  def test_tool_buttons_select_their_tool
    add_face(SQUARE)
    TOOLS.each do |name, tool|
      select_everything
      click(name)

      assert_instance_of tool, @model.tool
    end
  end

  def test_the_index_button_labels_edges
    add_face(SQUARE)
    select_everything
    click('Index Edges')

    assert(@model.entities.edges.all? { |edge| edge_id(edge) })
  end

  def test_the_export_button_asks_where_to_save
    UI.save_path = nil
    click('SVG Export')

    assert_equal 'Card.svg', UI.save_suggestion
  end

  private

  def commands
    UI.toolbar('Flattery').commands
  end

  def click(name)
    commands.find { |command| command.name == name }.click
  end
end
