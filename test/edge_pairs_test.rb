# frozen_string_literal: true

require 'test_helper'
require 'flattery/utils'
require 'flattery/edgepairs'

class EdgePairsTest < FlatteryTest
  def setup
    super
    @face = add_face(SQUARE)
    @group = @model.entities.add_group(add_face(SQUARE.map { |x, y, z| [x + 5, y, z] }))
  end

  def test_indexing_gives_every_selected_edge_its_own_id
    index_everything

    assert_equal 8, ids(all_edges).compact.uniq.length
    assert_equal [['Index Edges', :committed]], @model.operations
  end

  def test_without_selected_edges_nothing_is_indexed
    [nil, @face].each do |selected|
      @model.selection.add(selected) if selected
      Flattery.index_edges

      assert_match(/Select the edges/, Sketchup.status_text)
    end
    assert_equal 2, UI.beeps
    assert_empty ids(all_edges).compact
    assert_empty @model.operations
  end

  def test_new_ids_start_after_those_already_in_the_model
    @group.entities.edges.first.set_attribute('Unfold', 'edge_id', 1_000_000)
    @model.selection.add(@model.entities.edges.first)
    Flattery.index_edges

    assert_equal 1_000_001, edge_id(@model.entities.edges.first)
  end

  def test_indexing_a_selection_gives_only_those_edges_new_ids
    index_everything
    before = all_edges.to_h { |edge| [edge, edge_id(edge)] }
    @model.selection.add(@group)
    Flattery.index_edges

    assert(@model.entities.edges.all? { |edge| edge_id(edge) == before[edge] })
    assert(@group.entities.edges.none? { |edge| before.value?(edge_id(edge)) })
  end

  # As in a model indexed before Flattery stored the last ID.
  def test_a_model_without_a_stored_id_is_scanned_first
    selected, *others = @model.entities.edges
    nested = @group.entities.edges.first
    [others.first, nested].each { |edge| edge.set_attribute('Unfold', 'edge_id', 1) }
    @model.selection.add(selected)
    Flattery.index_edges

    assert_equal 2, edge_id(selected)
    assert_equal [nested], Flattery.paired_edges(others.first)
  end

  def test_the_last_id_is_stored_so_the_model_is_scanned_only_once
    index_everything

    assert_equal 8, last_id
    @model.selection.add(@group)
    @model.entities.define_singleton_method(:each) { |*| raise 'Scanned again' }
    Flattery.index_edges

    assert_equal (9..12).to_a, ids(@group.entities.edges).sort
    assert_equal 12, last_id
  end

  def test_the_id_of_a_deleted_edge_is_not_used_again
    index_everything
    @model.entities.clear!
    added = @model.entities.add_line([0, 0, 0], [0, 0, 1])
    index_everything

    assert_equal 9, edge_id(added)
  end

  # As after pasting from another indexed model.
  def test_the_sequence_catches_up_with_higher_ids_in_the_selection
    index_everything
    @group.entities.edges.first.set_attribute('Unfold', 'edge_id', 500)
    @model.selection.add(@group)
    Flattery.index_edges

    assert_equal (501..504).to_a, ids(@group.entities.edges).sort
    assert_equal 504, last_id
  end

  def test_each_model_has_its_own_sequence
    index_everything
    @model = Sketchup.active_model = FakeModel::Model.new('Other')
    edge = @model.entities.add_line([0, 0, 0], [0, 0, 1])
    index_everything

    assert_equal 1, edge_id(edge)
  end

  def test_pairs_are_the_other_edges_with_the_same_id
    one, same, other = @model.entities.edges
    nested = @group.entities.edges.first
    [one, same, nested].each { |edge| edge.set_attribute('Unfold', 'edge_id', 70) }
    other.set_attribute('Unfold', 'edge_id', 71)

    assert_equal [same, nested], Flattery.paired_edges(one)
    assert_equal [same], Flattery.paired_edges(one, @model.entities, recursive: false)
    assert_empty Flattery.paired_edges(other)
  end

  def test_an_edge_without_an_id_has_no_answer
    assert_nil Flattery.paired_edges(@model.entities.edges.first)
  end

  private

  def last_id
    @model.get_attribute('Unfold', 'last_edge_id')
  end

  def ids(edges)
    edges.map { |edge| edge_id(edge) }
  end

  def all_edges
    @model.entities.edges + @group.entities.edges
  end
end
