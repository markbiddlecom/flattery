# frozen_string_literal: true

require 'test_helper'
require 'flattery/reunitetool'

class ReuniteToolTest < FlatteryTest
  NEIGHBOR = SQUARE.map { |x, y, z| [x + 1, y, z] }.freeze

  # Two joined squares, with the second then turned and moved away, as when it
  # has been unfolded somewhere else.
  def setup
    super
    @home = add_face(SQUARE)
    @away = add_face(NEIGHBOR)
    Flattery.label_edges
    @home_edge = find_edge([1, 0, 0], [1, 1, 0])
    move_away
    @away_edge = (@away.edges & Flattery.paired_edges(@home_edge)).first
    @tool = Flattery::ReuniteTool.new
    @tool.activate
    @model.operations.clear
  end

  def test_clicking_the_selected_faces_edge_brings_it_back
    @model.selection.add(@away)
    click(@away_edge)

    assert_shape SQUARE, @home
    assert_shape NEIGHBOR, @away
    assert_equal 2, find_edge([1, 0, 0], [1, 1, 0]).faces.length
    assert_equal [['Reunite Edge', :committed]], @model.operations
  end

  def test_clicking_the_partner_edge_does_the_same
    @model.selection.add(@away)
    click(@home_edge)

    assert_shape NEIGHBOR, @away
  end

  def test_clicking_faces_toggles_their_selection
    click(@away)

    assert_equal [@away], @model.selection.to_a
    click(@away)

    assert_empty @model.selection
  end

  def test_clicking_empty_space_clears_the_selection
    click(@away)
    click(nil)

    assert_empty @model.selection
  end

  def test_an_edge_that_touches_no_selected_face_is_refused
    assert_refused(/does not touch selected faces/) { click(@away_edge) }
  end

  def test_an_edge_without_a_partner_is_refused
    @model.selection.add(@away)

    assert_refused(/has 0 paired edges/) { click((@away.edges - [@away_edge]).first) }
  end

  def test_an_edge_between_two_faces_is_refused
    add_face([[0, 0, 0], [0, 1, 0], [-1, 1, 0], [-1, 0, 0]])

    assert_refused(/has 2 faces/) { click(find_edge([0, 0, 0], [0, 1, 0])) }
  end

  def test_a_partner_between_two_faces_is_refused
    @model.selection.add(@away)
    add_face([[1, 0, 0], [2, 0, 0], [2, 1, 0], [1, 1, 0]])

    assert_refused(/Paired edge has 2 faces/) { click(@away_edge) }
  end

  def test_a_collision_aborts_the_move
    # SketchUp splits edges that cross, which the fake can't do by itself.
    split = @model.entities.add_line([8, 8, 0], [9, 9, 0])
    @model.entities.define_singleton_method(:absorb) { |group| super(group) << split }
    @model.selection.add(@away)
    click(@away_edge)

    assert_match(/collision/, Sketchup.status_text)
    assert_equal [['Reunite Edge', :aborted]], @model.operations
  end

  def test_both_ends_of_an_edge_are_counted
    assert_equal 2, @tool.count_verticies([@home_edge])
  end

  def test_hovering_highlights_the_partner
    hover(@home_edge)
    @tool.draw(@view)

    assert_equal [[@away_edge.start.position, @away_edge.end.position]], @view.lines
    @view.clear_drawing
    hover(nil)
    @tool.draw(@view)

    assert_empty @view.lines
  end

  def test_the_view_is_redrawn_when_the_tool_is_left_or_resumed
    %i[suspend resume deactivate].each do |event|
      assert_difference_in_redraws { @tool.public_send(event, @view) }
    end
  end

  private

  def move_away
    group = @model.entities.add_group(@away)
    turn = Geom::Transformation.new(Geom::Point3d.new, Geom::Vector3d.new(0, 0, 1), Math::PI / 3)
    group.transform!(Geom::Transformation.new([5, 5, 0]) * turn)
    group.explode
  end

  def click(entity)
    @view.point_at(entity)
    @tool.onLButtonUp(0, 0, 0, @view)
  end

  def hover(entity)
    @view.point_at(entity)
    @tool.onMouseMove(0, 0, 0, @view)
  end

  def assert_refused(message)
    before = corners(@away)
    yield

    assert_match message, Sketchup.status_text
    assert_equal 1, UI.beeps
    assert_equal before, corners(@away)
    assert_empty @model.operations
  end
end
