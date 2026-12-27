# frozen_string_literal: true

# Copyright (c) 2010 Andrew Stoneman
#
# Permission is hereby granted, free of charge, to any person obtaining a copy
# of this software and associated documentation files (the "Software"), to deal
# in the Software without restriction, including without limitation the rights
# to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
# copies of the Software, and to permit persons to whom the Software is
# furnished to do so, subject to the following conditions:
#
# The above copyright notice and this permission notice shall be included in
# all copies or substantial portions of the Software.
#
# THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
# IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
# FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
# AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
# LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
# OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN
# THE SOFTWARE.

Sketchup.require 'flattery/unfoldtool'
Sketchup.require 'flattery/reunitetool'
Sketchup.require 'flattery/tabtool'
Sketchup.require 'flattery/svgexport'
Sketchup.require 'flattery/edgepairs'

# The toolbar and its buttons.
module Flattery
  # Keeps a tool's button pressed while the tool is active.
  def self.button_state(tool_class)
    active = Sketchup.active_model&.tools&.active_tool
    active.is_a?(tool_class) ? MF_CHECKED : MF_UNCHECKED
  end

  toolbar = UI.toolbar('Flattery')

  cmd = UI::Command.new('Index Edges') do
    index_edges
  end
  cmd.small_icon = 'IndexLarge.png'
  cmd.large_icon = 'IndexLarge.png'
  cmd.tooltip = 'Index Edges'
  cmd.status_bar_text = 'Index the selected edges to enable reuniting and tab hints'
  cmd.menu_text = 'Index Edges'
  cmd.set_validation_proc { MF_UNCHECKED }

  toolbar.add_item cmd

  cmd = UI::Command.new('Unfold Tool') do
    UnfoldTool.start
  end
  cmd.small_icon = 'UnfoldLarge.png'
  cmd.large_icon = 'UnfoldLarge.png'
  cmd.tooltip = 'Unfold Faces'
  cmd.status_bar_text = 'Unfold the faces of the selected part to flatten it'
  cmd.menu_text = 'Unfold'
  cmd.set_validation_proc { button_state(UnfoldTool) }

  toolbar.add_item cmd

  cmd = UI::Command.new('Reunite Tool') do
    Sketchup.active_model.select_tool ReuniteTool.new
  end
  cmd.small_icon = 'ReuniteLarge.png'
  cmd.large_icon = 'ReuniteLarge.png'
  cmd.tooltip = 'Reunite Edges'
  cmd.status_bar_text = 'Move faces to reattach a split edge'
  cmd.menu_text = 'Reunite Edges'
  cmd.set_validation_proc { button_state(ReuniteTool) }

  toolbar.add_item cmd

  cmd = UI::Command.new('Tab Tool') do
    Sketchup.active_model.select_tool TabTool.new
  end
  cmd.small_icon = 'TabLarge.png'
  cmd.large_icon = 'TabLarge.png'
  cmd.tooltip = 'Add tabs'
  cmd.status_bar_text = 'Click an edge to add a tab to it'
  cmd.menu_text = 'Add Tabs'
  cmd.set_validation_proc { button_state(TabTool) }

  toolbar.add_item cmd

  cmd = UI::Command.new('SVG Export') do
    export_svg
  end
  cmd.small_icon = 'SvgLarge.png'
  cmd.large_icon = 'SvgLarge.png'
  cmd.tooltip = 'SVG Export'
  cmd.status_bar_text = 'Export a flattened group to svg'
  cmd.menu_text = 'SVG Export'
  cmd.set_validation_proc { MF_UNCHECKED }

  toolbar.add_item cmd
  toolbar.show
end
