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
    index_everything
    @tool = Flattery::UnfoldTool.new
  end

  def test_starting_indexes_the_selection_and_then_clears_it
    clear_ids
    @model.operations.clear
    selected = @right.edges
    selected.each { |edge| @model.selection.add(edge) }
    Flattery::UnfoldTool.start

    assert_equal selected.to_set, @model.entities.edges.select { |edge| edge_id(edge) }.to_set
    assert_equal [['Index Edges', :committed]], @model.operations
    assert_empty @model.selection
    assert_instance_of Flattery::UnfoldTool, @model.tool
  end

  def test_starting_keeps_the_ids_that_edges_already_have
    before = @model.entities.edges.to_h { |edge| [edge, edge_id(edge)] }
    added = @model.entities.add_line([5, 0, 0], [6, 0, 0])
    select_everything
    Flattery::UnfoldTool.start

    before.each { |edge, id| assert_equal id, edge_id(edge) }
    assert_equal before.values.max + 1, edge_id(added)
  end

  def test_starting_on_an_indexed_selection_adds_no_undo_step
    @model.operations.clear
    select_everything
    Flattery::UnfoldTool.start

    assert_empty @model.operations
    assert_instance_of Flattery::UnfoldTool, @model.tool
  end

  def test_it_does_not_start_without_selected_edges
    [nil, @right].each do |selected|
      @model.selection.add(selected) if selected
      Flattery::UnfoldTool.start

      assert_nil @model.tool
      assert_match(/Select the part to unfold/, Sketchup.status_text)
    end
    assert_equal 2, UI.beeps
    assert_equal [@right], @model.selection.to_a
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

  def clear_ids
    @model.entities.edges.each { |edge| edge.set_attribute('Unfold', 'edge_id', nil) }
  end

  def click(entity, flags = 0)
    @view.point_at(entity)
    @tool.onLButtonUp(flags, 0, 0, @view)
  end
end
