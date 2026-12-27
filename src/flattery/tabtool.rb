# frozen_string_literal: true

# Copyright (c) 2010 Andrew Stoneman
# Modification for Sketchup 2014 by jiminy-billy-bob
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

# The Tab tool.
module Flattery
  # Adds glue tabs to edges, by double-clicking, dragging or typing a size.
  class TabTool
    TAB_WIDTH = 0.25

    # Takes the place of the view, to measure a preview instead of drawing it.
    PreviewBounds = Struct.new(:bounds) do
      def draw_polyline(*points)
        points.each { |point| bounds.add(point) }
      end
    end

    def reset(view)
      @hover_edge = nil
      @pair_edges = []
      @active_edge = nil
      @active_plane = nil
      @xdown = 0
      @ydown = 0
      @width = 0
      @inset = 0
      @dragging = false

      return unless view

      view.invalidate
    end

    def update_flags(flags, view); end

    def width_and_inset(line)
      point = @edge_transformation * @active_plane.intersect_line(line)
      width = point.distance_to_line(@active_edge.line)
      inset = (point - @active_edge.start.position).dot(@active_edge.line[1].normalize)

      [width, inset]
    end

    # |-------------------| <- inset
    #                __--\     ---
    #            __--     \     |
    #        __--          \    | <- width
    #    __--               \   |
    # __--                    \  |
    #------------------------- ---
    def triangle_tab(edge, width, inset, draw_view = nil, draw_reversed: false)
      return if !edge || edge.faces.length != 1

      face = edge.faces[0]
      plane = Flattery.plane_for_entity(face)
      start_pt = edge.start.position
      end_pt = edge.end.position
      x_vec = edge.line[1].normalize # Along the edge
      length = edge.length
      if edge.reversed_in?(face) ^ draw_reversed
        x_vec.reverse!
        start_pt, end_pt = end_pt, start_pt
        inset = length - inset # Inset is measured from edge.start, regardless of reversedness
      end
      y_vec = x_vec * plane.normal # Perpendicular to the edge, away from the face
      z_vec = plane.normal

      transformation = Geom::Transformation.new(x_vec, y_vec, z_vec, start_pt)

      p1 = start_pt
      p2 = transformation * [inset, width, 0]
      p3 = end_pt

      if draw_view
        transformations = Flattery.transformations_for_entity(edge)
        transformations.each do |t|
          draw_view.draw_polyline(t * p1, t * p2, t * p3)
        end
      else
        Flattery.operation(edge.model, 'Add Tab') { edge.parent.entities.add_face([p1, p2, p3]) }
      end
    end

    # |--| <- inset       -> |--|
    #   /-------------------\
    #  /   |                 \
    # /    | <- width         \
    # /     |                   \
    #----------------------------
    def trapezoid_tab(edge, width, inset, draw_view = nil, draw_reversed: false)
      return if !edge || edge.faces.length != 1

      length = edge.length

      inset = length - inset if length <= inset * 2

      # The slopes meet in the middle, leaving no flat top. SketchUp treats
      # points within 0.001 in as the same, and rejects a face that has both.
      if (length - (inset * 2)).to_f < 0.001
        triangle_tab(edge, width, length / 2, draw_view, draw_reversed: draw_reversed)
        return
      end

      face = edge.faces[0]
      plane = Flattery.plane_for_entity(face)
      start_pt = edge.start.position
      end_pt = edge.end.position
      x_vec = edge.line[1].normalize # Along the edge
      if edge.reversed_in?(face) ^ draw_reversed
        x_vec.reverse!
        start_pt, end_pt = end_pt, start_pt
      end
      y_vec = x_vec * plane.normal # Perpendicular to the edge, away from the face
      z_vec = plane.normal

      transformation = Geom::Transformation.new(x_vec, y_vec, z_vec, start_pt)

      p1 = start_pt
      p2 = transformation * [inset, width, 0]
      p3 = transformation * [length - inset, width, 0]
      p4 = end_pt

      if draw_view
        transformations = Flattery.transformations_for_entity(edge)
        transformations.each do |t|
          draw_view.draw_polyline(t * p1, t * p2, t * p3, t * p4)
        end
      else
        Flattery.operation(edge.model, 'Add Tab') { edge.parent.entities.add_face([p1, p2, p3, p4]) }
      end
    end

    def tab(edge, width, inset, draw_view = nil, draw_reversed: false)
      if @trapezoid
        trapezoid_tab(edge, width, inset, draw_view, draw_reversed: draw_reversed)
      else
        triangle_tab(edge, width, inset, draw_view, draw_reversed: draw_reversed)
      end
    end

    def auto_tab(edge)
      if @trapezoid
        if edge.length >= TAB_WIDTH * 2
          trapezoid_tab(edge, TAB_WIDTH, TAB_WIDTH)
        else
          triangle_tab(edge, edge.length / 2, edge.length / 2)
        end
      else
        triangle_tab(edge, TAB_WIDTH, edge.length / 2)
      end
    end

    def activate
      @hover_edge = nil
      @pair_edges = []
      @trapezoid = true
      reset(nil)
    end

    # Lets SketchUp pass on sizes typed in the Measurements box.
    def enableVCB?
      true
    end

    # The highlights disappear while another tool is in use.
    def suspend(view)
      view.invalidate
    end

    def resume(view)
      view.invalidate
    end

    def deactivate(view)
      view.invalidate
    end

    def onSetCursor
      Flattery.show_cursor('TabCursor.png')
    end

    def onMouseMove(flags, x, y, view)
      update_flags(flags, view)
      ph = view.pick_helper
      ph.do_pick x, y

      if @active_edge
        @dragging = true if (x - @xdown).abs > 10 || (y - @ydown).abs > 10

        if @dragging
          ray = view.pickray(x, y)
          @width, @inset = width_and_inset(ray)
          Sketchup.set_status_text("#{@width.to_l}, #{@inset.to_l}", SB_VCB_VALUE)
          view.invalidate
        end
      else
        edge = ph.picked_edge

        if edge != @hover_edge
          @hover_edge = edge

          @pair_edges = if edge
                          Flattery.paired_edges(edge) || []
                        else
                          []
                        end

          view.invalidate
        end
      end
    end

    # A tab preview can reach outside the model, where it would be cut off.
    def getExtents
      bounds = Sketchup.active_model.bounds
      return bounds unless @active_edge && @dragging

      preview = PreviewBounds.new(bounds)
      tab(@active_edge, @width, @inset, preview)
      @pair_edges.each { |edge| tab(edge, @width, @inset, preview, draw_reversed: true) }
      bounds
    end

    def draw(view)
      if @active_edge && @dragging

        tab(@active_edge, @width, @inset, view)
        @pair_edges.each do |edge|
          view.drawing_color = Sketchup::Color.new(255, 0, 0)
          tab(edge, @width, @inset, view, draw_reversed: true)
        end
      else
        @pair_edges.each do |edge|
          view.drawing_color = Sketchup::Color.new(255, 0, 0)
          view.line_width = 3
          Flattery.transformations_for_entity(edge).each do |transformation|
            x = view.screen_coords(transformation * edge.start.position)
            y = view.screen_coords(transformation * edge.end.position)
            view = view.draw2d(GL_LINES, [x, y])
          end
        end
      end
    end

    def onLButtonDown(flags, x, y, view)
      update_flags(flags, view)

      if @active_edge
        if @dragging
          ray = view.pickray(x, y)
          width, inset = width_and_inset(ray)

          tab(@active_edge, width, inset)
        else
          auto_tab(@active_edge)
        end
        reset(view)
        return
      end

      reset(view)
      ph = view.pick_helper
      ph.do_pick x, y
      edge = ph.picked_edge

      return unless edge && edge.faces.length == 1

      @active_edge = edge
      @xdown = x
      @ydown = y

      face = edge.faces[0]
      @active_plane = Flattery.plane_for_entity(face)
      @pair_edges = Flattery.paired_edges(edge) || []

      ph.count.times do |i|
        if ph.leaf_at(i) == edge
          @edge_transformation = ph.transformation_at(i).inverse
          @active_plane.transform!(ph.transformation_at(i))
        end
      end
    end

    def onLButtonUp(flags, x, y, view)
      update_flags(flags, view)
      return unless @active_edge && @dragging

      ray = view.pickray(x, y)
      width, inset = width_and_inset(ray)

      tab(@active_edge, width, inset)
      reset(view)
    end

    def onLButtonDoubleClick(flags, _x, _y, view)
      update_flags(flags, view)
      return unless @active_edge

      auto_tab(@active_edge)
      reset(view)
    end

    def onUserText(text, view)
      return unless @active_edge

      # The user may type in something that we can't parse as a length
      # so we set up some exception handling to trap that

      bits = text.split(',')

      if bits.length > 2
        UI.beep
        Sketchup.set_status_text 'Too many values.', SB_PROMPT
        Sketchup.set_status_text '', SB_VCB_VALUE
        return
      elsif bits.length == 2
        begin
          width = bits[0].strip.to_l
          inset = bits[1].strip.to_l
        rescue StandardError
          # Error parsing the text
          UI.beep
          Sketchup.set_status_text "Cannot convert #{text} to Lengths", SB_PROMPT
          Sketchup.set_status_text '', SB_VCB_VALUE
          return
        end
      else
        begin
          width = bits[0].strip.to_l
        rescue StandardError
          # Error parsing the text
          UI.beep
          Sketchup.set_status_text "Cannot convert #{text} to a Length", SB_PROMPT
          Sketchup.set_status_text '', SB_VCB_VALUE
          return
        end

        inset = if @trapezoid
                  width
                else
                  @active_edge.length / 2
                end
      end

      tab(@active_edge, width, inset)

      reset(view)
    end

    def onKeyDown(key, _repeat, _flags, view)
      return unless key == VK_CONTROL

      @trapezoid = !@trapezoid
      view.invalidate
    end

    def onKeyUp(_key, _repeat, flags, view)
      update_flags(flags, view)
    end

    # The first Esc only cancels a tab that is being dragged out.
    def onCancel(reason, view)
      dragging = @dragging
      reset(view)
      Flattery.exit_tool_on_escape(reason, view) unless dragging
    end
  end
end
