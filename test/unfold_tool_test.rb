# frozen_string_literal: true

require 'test_helper'
require 'flattery/edgepairs'
require 'flattery/unfoldtool'

class UnfoldToolTest < FlatteryTest
  # The top of a box and two of its sides, all facing outward.
  RIGHT = [[1, 0, 0], [1, 0, -1], [1, 1, -1], [1, 1, 0]].freeze
  LEFT = [[0, 0, 0], [0, 1, 0], [0, 1, -1], [0, 0, -1]].freeze

  def setup
    super
    @top, @right, @left = [SQUARE, RIGHT, LEFT].map { |points| add_face(points) }
    @tool = Flattery::UnfoldTool.new
    @tool.activate
  end

  def test_activating_labels_the_edges
    assert(@model.entities.edges.all? { |edge| edge_id(edge) })
  end

  def test_the_first_click_selects_a_face
    click(@right)

    assert_equal [@right], @model.selection.to_a
    assert_equal 3, @model.entities.faces.length
  end

  def test_the_second_click_unfolds_onto_the_picked_face
    fold = edge_id(find_edge([1, 0, 0], [1, 1, 0]))
    click(@right)
    click(@top)
    pattern = @model.selection.first

    assert_shape SQUARE, @top
    assert_shape SQUARE.map { |x, y, z| [x + 1, y, z] }, @right
    assert_equal Geom::Vector3d.new(0, 0, 1), @right.normal
    assert_equal [pattern], @model.selection.to_a
    assert_equal [@top, @right].to_set, pattern.entities.faces.to_set
    assert_equal fold, edge_id(find_edge([1, 0, 0], [1, 1, 0], pattern.entities))
    assert_equal ['Unfold Faces', :committed], @model.operations.last
  end

  def test_unfolded_faces_share_their_fold
    click(@right)
    click(@top)
    pattern = @model.selection.first

    assert_equal 7, pattern.entities.edges.length
    assert_equal 2, find_edge([1, 0, 0], [1, 1, 0], pattern.entities).faces.length
  end

  def test_the_face_left_behind_keeps_a_paired_edge
    click(@right)
    click(@top)
    left_behind = find_edge([0, 0, 0], [0, 1, 0])
    moved = find_edge([0, 0, 0], [0, 1, 0], @model.selection.first.entities)

    assert_equal [@left], left_behind.faces
    assert_equal [moved], Flattery.paired_edges(left_behind)
  end

  def test_an_unfolded_group_unfolds_onto_the_next_face
    [@right, @top, @left].each { |face| click(face) }

    assert_shape LEFT, @left
    assert_shape LEFT.map { |x, y, z| [x, y, z + 1] }, @top
    assert_shape LEFT.map { |x, y, z| [x, y, z + 2] }, @right
  end

  def test_shift_selects_several_faces_to_unfold_together
    click(@right)
    click(@left, CONSTRAIN_MODIFIER_KEY)
    click(@top)

    assert_shape SQUARE.map { |x, y, z| [x + 1, y, z] }, @right
    assert_shape SQUARE.map { |x, y, z| [x - 1, y, z] }, @left
    assert_equal 3, @model.selection.first.entities.faces.length
  end

  def test_clicking_empty_space_clears_the_selection
    click(@right)
    click(nil)

    assert_empty @model.selection
  end

  def test_a_failed_unfold_is_undone
    empty = @model.entities.add_group
    click(empty)

    assert_raises(NoMethodError) { click(@top) }
    assert_equal ['Unfold Faces', :aborted], @model.operations.last
  end

  private

  def click(entity, flags = 0)
    @view.point_at(entity)
    @tool.onLButtonUp(flags, 0, 0, @view)
  end
end
