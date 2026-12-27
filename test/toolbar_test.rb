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

  def test_only_the_active_tools_button_is_pressed
    add_face(SQUARE)

    assert_empty pressed
    TOOLS.each_key do |name|
      select_everything
      click(name)

      assert_equal [name], pressed
    end
    @model.select_tool(nil)

    assert_empty pressed
  end

  def test_buttons_are_not_pressed_without_a_model
    Sketchup.active_model = nil

    assert_empty pressed
  end

  def test_escape_exits_the_tools_but_undo_does_not
    TOOLS.each_value do |tool|
      @model.select_tool(tool.new.tap { |t| t.activate if t.respond_to?(:activate) })
      @model.tool.onCancel(2, @view)

      assert_instance_of tool, @model.tool
      @model.tool.onCancel(0, @view)

      assert_nil @model.tool
    end
  end

  def test_each_tool_has_its_own_cursor
    cursors = TOOLS.values.map do |tool|
      assert tool.new.onSetCursor
      UI.cursor
    end

    assert_equal cursors, cursors.uniq
    cursors.each { |path, *tip| assert_equal [[32, 32], [0, 0]], [png_size(path), tip] }
  end

  def test_cursors_are_only_loaded_once
    2.times { Flattery::TabTool.new.onSetCursor }

    assert_equal UI.cursors.uniq, UI.cursors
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

  def pressed
    commands.select { |command| command.state == MF_CHECKED }.map(&:name)
  end

  def png_size(path)
    File.binread(path, 8, 16).unpack('N2')
  end

  def click(name)
    commands.find { |command| command.name == name }.click
  end
end
