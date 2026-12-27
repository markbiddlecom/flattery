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

Sketchup.require 'flattery/utils'
Sketchup.require 'flattery/edgepairs'

# The Unfold tool.
module Flattery
  # Rotates the selected faces into the plane of the clicked face and groups them.
  class UnfoldTool
    # Indexes the selected part, so that its split edges can be reunited, and
    # then clears the selection, so that the first click picks the first face.
    def self.start
      edges = Flattery.selected_edges('Select the part to unfold first, including its edges.')
      return unless edges

      Flattery.index_missing_edges(edges)
      model = Sketchup.active_model
      model.selection.clear
      model.select_tool(new)
    end

    def onSetCursor
      Flattery.show_cursor('UnfoldCursor.png')
    end

    def onCancel(reason, view)
      Flattery.exit_tool_on_escape(reason, view)
    end

    # The onLButtonUp method is called when the user releases the left mouse button.
    def onLButtonUp(flags, x, y, view)
      ph = view.pick_helper
      ph.do_pick x, y
      pick = ph.best_picked

      unless pick
        view.model.selection.clear
        return
      end

      if view.model.selection.empty? || flags.anybits?(CONSTRAIN_MODIFIER_KEY)
        view.model.selection.toggle(pick)
        return
      end

      # Everything grouped here is in the group being edited.
      Flattery.operation(view.model, 'Unfold Faces') do
        entities = []

        view.model.selection.each do |selection|
          if Flattery.face?(selection)
            group = view.model.active_entities.add_group(selection) # rubocop:disable SketchupSuggestions/AddGroup
          elsif Flattery.container?(selection)
            group = selection
          else
            next
          end

          plane1 = Flattery.plane_for_entity(group)
          plane2 = Flattery.plane_for_entity(pick)

          next unless plane2

          group.transform!(plane1.transformation_to(plane2))

          entities.push(group)
        end

        entities.push(pick)

        group = view.model.active_entities.add_group(entities) # rubocop:disable SketchupSuggestions/AddGroup
        entities.each do |e|
          e.explode if Flattery.group?(e)
        end

        view.model.selection.clear
        view.model.selection.add(group)
      end
    end
  end
end
