# frozen_string_literal: true

require 'test_helper'
require 'flattery/edgepairs'
require 'flattery/tabtool'

class TabToolTest < FlatteryTest
  def setup
    super
    @face = add_face(SQUARE)
    @edge = find_edge([1, 0, 0], [1, 1, 0])
    @tool = Flattery::TabTool.new
    @tool.activate
  end

  def test_double_clicking_adds_a_quarter_inch_tab
    double_click(@edge)

    assert_tab [[1, 0, 0], [1.25, 0.25, 0], [1.25, 0.75, 0], [1, 1, 0]]
    assert_equal [['Add Tab', :committed]], @model.operations
  end

  def test_the_tab_goes_outside_on_every_side
    @face.edges.each { |edge| double_click(edge) }
    outer = tabs.map { |tab| (corners(tab) - corners(SQUARE)).sort }

    assert_equal [[[-0.25, 0.25, 0], [-0.25, 0.75, 0]], [[0.25, -0.25, 0], [0.75, -0.25, 0]],
                  [[0.25, 1.25, 0], [0.75, 1.25, 0]], [[1.25, 0.25, 0], [1.25, 0.75, 0]]], outer.sort
  end

  def test_the_tab_goes_outside_when_the_edge_runs_the_other_way
    edge = add_backward_edge
    double_click(edge)

    assert edge.reversed_in?(edge.faces.first)
    assert_tab [[4, 0, 0], [4.25, 0.25, 0], [4.25, 0.75, 0], [4, 1, 0]]
  end

  def test_a_short_edge_gets_a_triangle
    add_face([[3, 0, 0], [3.4, 0, 0], [3.4, 1, 0], [3, 1, 0]])
    double_click(find_edge([3, 0, 0], [3.4, 0, 0]))

    assert_tab [[3, 0, 0], [3.2, -0.2, 0], [3.4, 0, 0]]
  end

  # When the slopes meet in the middle there is no flat top left, and SketchUp
  # refuses a face with two corners in the same place.
  def test_an_edge_twice_the_tab_width_gets_a_triangle
    # The second is over by less than SketchUp's tolerance.
    [0.5, 0.5004].each do |length|
      add_face([[3, 0, 0], [3 + length, 0, 0], [3 + length, 1, 0], [3, 1, 0]])
      double_click(find_edge([3, 0, 0], [3 + length, 0, 0]))

      assert_tab [[3, 0, 0], [3 + (length / 2), -0.25, 0], [3 + length, 0, 0]]
      @model.entities.clear!
    end
  end

  def test_an_edge_just_over_twice_the_tab_width_keeps_its_flat_top
    add_face([[3, 0, 0], [3.51, 0, 0], [3.51, 1, 0], [3, 1, 0]])
    double_click(find_edge([3, 0, 0], [3.51, 0, 0]))

    assert_tab [[3, 0, 0], [3.25, -0.25, 0], [3.26, -0.25, 0], [3.51, 0, 0]]
  end

  def test_typing_half_the_edge_length_gives_a_triangle
    type(@edge, '0.5')

    assert_tab [[1, 0, 0], [1.5, 0.5, 0], [1, 1, 0]]
  end

  def test_dragging_to_the_middle_gives_a_triangle
    drag(@edge, 130, 50)
    @tool.draw(@view)
    @tool.onLButtonUp(0, 130, 50, @view)
    triangle = [[1, 0, 0], [1.3, 0.5, 0], [1, 1, 0]]

    assert_shape triangle, @view.polylines.first
    assert_tab triangle
  end

  def test_control_switches_to_triangles_and_back
    press_control
    double_click(@edge)

    assert_tab [[1, 0, 0], [1.25, 0.5, 0], [1, 1, 0]]
    press_control
    double_click(find_edge([0, 0, 0], [1, 0, 0]))

    assert_tab [[0, 0, 0], [0.25, -0.25, 0], [0.75, -0.25, 0], [1, 0, 0]]
  end

  def test_typing_a_width_uses_it_for_the_inset_too
    type(@edge, '0.3')

    assert_tab [[1, 0, 0], [1.3, 0.3, 0], [1.3, 0.7, 0], [1, 1, 0]]
  end

  def test_typing_a_width_and_an_inset
    type(@edge, '0.5, 0.1')

    assert_tab [[1, 0, 0], [1.5, 0.1, 0], [1.5, 0.9, 0], [1, 1, 0]]
  end

  def test_typing_a_width_for_a_triangle_centers_it
    press_control
    type(@edge, '0.3')

    assert_tab [[1, 0, 0], [1.3, 0.5, 0], [1, 1, 0]]
  end

  def test_text_that_is_not_a_size_is_refused
    ['wide', '0.1, wide', '1, 2, 3', ''].each_with_index do |text, index|
      type(@edge, text)

      assert_empty tabs
      assert_equal index + 1, UI.beeps
      assert_match(/Cannot convert|Too many values/, Sketchup.status_text)
    end
  end

  def test_typing_without_an_edge_does_nothing
    @tool.onUserText('0.3', @view)

    assert_empty tabs
  end

  def test_dragging_sets_the_width_and_inset
    drag(@edge, 150, 20)
    @tool.onLButtonUp(0, 150, 20, @view)

    assert_tab [[1, 0, 0], [1.5, 0.2, 0], [1.5, 0.8, 0], [1, 1, 0]]
  end

  def test_dragging_past_the_middle_gives_the_same_tab
    drag(@edge, 150, 80)
    @tool.onLButtonUp(0, 150, 80, @view)

    assert_tab [[1, 0, 0], [1.5, 0.2, 0], [1.5, 0.8, 0], [1, 1, 0]]
  end

  def test_a_second_click_finishes_a_dragged_triangle
    press_control
    drag(@edge, 150, 20)
    @tool.onLButtonDown(0, 150, 20, @view)

    assert_tab [[1, 0, 0], [1.5, 0.2, 0], [1, 1, 0]]
  end

  def test_a_dragged_triangle_follows_the_cursor_when_the_edge_runs_the_other_way
    press_control
    drag(add_backward_edge, 450, 20)
    @tool.onLButtonUp(0, 450, 20, @view)

    assert_tab [[4, 0, 0], [4.5, 0.2, 0], [4, 1, 0]]
  end

  def test_a_small_movement_is_not_a_drag
    drag(@edge, 5, 5)
    @tool.onLButtonUp(0, 5, 5, @view)

    assert_empty tabs
    @tool.onLButtonDoubleClick(0, 5, 5, @view)

    assert_equal 1, tabs.length
  end

  def test_a_tab_in_a_moved_group_is_measured_in_that_group
    group = @model.entities.add_group(@face)
    # Tilted by 60 degrees, so that everything looks half as wide from above.
    tilt = Geom::Transformation.new(Geom::Point3d.new, Geom::Vector3d.new(0, 1, 0), Math::PI / 3)
    move = Geom::Transformation.new([2, 0, 0]) * tilt
    group.transform!(move)
    drag(@edge, 275, 20, move)
    @tool.onLButtonUp(0, 275, 20, @view)

    assert_shape [[1, 0, 0], [1.5, 0.2, 0], [1.5, 0.8, 0], [1, 1, 0]], group.entities.faces.last
  end

  def test_dragging_previews_the_tab_on_the_edge_and_its_partner
    add_partner
    drag(@edge, 150, 20)
    @tool.draw(@view)
    own, partner = @view.polylines

    assert_shape [[1, 0, 0], [1.5, 0.2, 0], [1.5, 0.8, 0], [1, 1, 0]], own
    # Drawn over the partner's face, where the tab will be glued.
    assert_shape [[3, 0, 0], [3.5, 0.2, 0], [3.5, 0.8, 0], [3, 1, 0]], mirror(partner)
    assert_empty tabs
  end

  def test_hovering_highlights_the_partner
    partner = add_partner
    @view.point_at(@edge)
    @tool.onMouseMove(0, 0, 0, @view)
    @tool.draw(@view)

    assert_equal [[partner.start.position, partner.end.position]], @view.lines
  end

  def test_an_edge_between_two_faces_gets_no_tab
    add_face(SQUARE.map { |x, y, z| [x + 1, y, z] })
    before = @model.entities.faces
    double_click(@edge)

    assert_equal before, @model.entities.faces
  end

  def test_escape_cancels
    press(@edge)
    @tool.onCancel(0, @view)
    @tool.onLButtonDoubleClick(0, 0, 0, @view)

    assert_empty tabs
  end

  def test_escape_cancels_a_dragged_tab_before_exiting
    @model.select_tool(@tool)
    drag(@edge, 150, 20)
    @tool.onCancel(0, @view)

    assert_same @tool, @model.tool
    assert_empty tabs
    @tool.onCancel(0, @view)

    assert_nil @model.tool
  end

  def test_typed_sizes_are_accepted
    assert_predicate @tool, :enableVCB?
  end

  def test_the_preview_is_inside_the_drawing_bounds
    add_partner
    # Wide enough for both previews to reach past the model.
    drag(@edge, 600, 20)
    @tool.draw(@view)
    bounds = @tool.getExtents

    assert_equal 2, @view.polylines.length
    @view.polylines.flatten.each { |point| assert_inside bounds, point }
  end

  def test_a_preview_past_the_model_extends_the_bounds
    drag(@edge, 150, 20)

    assert_equal Geom::Point3d.new(1.5, 1, 0), @tool.getExtents.max
    @tool.onCancel(0, @view)

    assert_equal Geom::Point3d.new(1, 1, 0), @tool.getExtents.max
  end

  def test_a_failed_tab_is_undone
    assert_raises(ArgumentError) { type(@edge, '0, 0') }
    assert_equal [['Add Tab', :aborted]], @model.operations
  end

  def test_the_view_is_redrawn_when_the_tool_is_left_or_resumed
    %i[suspend resume deactivate].each do |event|
      assert_difference_in_redraws { @tool.public_send(event, @view) }
    end
  end

  private

  def assert_inside(bounds, point)
    [bounds.min.to_a, point.to_a, bounds.max.to_a].transpose.each do |low, value, high|
      assert_includes (low - 0.001)..(high + 0.001), value
    end
  end

  # The right edge of another square, drawn from top to bottom.
  def add_backward_edge
    @model.entities.add_line([4, 1, 0], [4, 0, 0])
    add_face(SQUARE.map { |x, y, z| [x + 3, y, z] })
    find_edge([4, 0, 0], [4, 1, 0])
  end

  # Another square, whose right edge has the same ID as the first one's.
  def add_partner
    add_face(SQUARE.map { |x, y, z| [x + 3, y, z] })
    partner = find_edge([4, 0, 0], [4, 1, 0])
    [@edge, partner].each { |edge| edge.set_attribute('Unfold', 'edge_id', 90) }
    partner
  end

  # Reflects points across the middle of the partner's face, x = 3.5.
  def mirror(points)
    points.map { |point| Geom::Point3d.new(7 - point.x, point.y, point.z) }
  end

  def press(edge, transformation = Geom::Transformation.new)
    @view.point_at(edge, transformation)
    @tool.onLButtonDown(0, 0, 0, @view)
  end

  def double_click(edge)
    press(edge)
    @tool.onLButtonUp(0, 0, 0, @view)
    @tool.onLButtonDoubleClick(0, 0, 0, @view)
  end

  def drag(edge, x, y, transformation = Geom::Transformation.new)
    press(edge, transformation)
    @tool.onMouseMove(0, x, y, @view)
  end

  def type(edge, text)
    press(edge)
    @tool.onUserText(text, @view)
    @tool.onCancel(0, @view)
  end

  def press_control
    @tool.onKeyDown(VK_CONTROL, 0, 0, @view)
  end

  # Tabs are the faces that aren't the squares the tests start with.
  def tabs
    @model.entities.faces.reject { |face| face.points.all? { |p| [0, 1].include?(p.y.round(6)) } }
  end

  def assert_tab(expected)
    assert_shape expected, @model.entities.faces.last
  end
end
