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

  def test_indexing_gives_every_edge_its_own_id
    Flattery.index_edges

    assert_equal 8, ids(all_edges).compact.uniq.length
    assert_equal [['Index Edges', :committed]], @model.operations
  end

  def test_indexing_again_keeps_ids_and_fills_gaps
    Flattery.index_edges
    before = ids(all_edges)
    added = @model.entities.add_line([0, 0, 0], [0, 0, 1])
    Flattery.index_edges

    assert_equal before, ids(all_edges - [added])
    refute_nil edge_id(added)
    refute_includes before, edge_id(added)
  end

  def test_new_ids_start_after_those_already_in_the_model
    @group.entities.edges.first.set_attribute('Unfold', 'edge_id', 1_000_000)
    Flattery.index_edges

    assert_equal 1_000_000, ids(all_edges).min
  end

  def test_indexing_a_selection_gives_only_those_edges_new_ids
    Flattery.index_edges
    before = all_edges.to_h { |edge| [edge, edge_id(edge)] }
    @model.selection.add(@group)
    Flattery.index_edges

    assert(@model.entities.edges.all? { |edge| edge_id(edge) == before[edge] })
    assert(@group.entities.edges.none? { |edge| before.value?(edge_id(edge)) })
  end

  # As when an indexed model is reopened: the next number Flattery would use is
  # already taken by an edge outside the selection.
  def test_indexing_a_selection_avoids_ids_used_elsewhere_in_the_model
    selected, *others = @model.entities.edges
    Flattery.label_edges
    taken = ids(all_edges).max + 1
    nested = @group.entities.edges.first
    [others.first, nested].each { |edge| edge.set_attribute('Unfold', 'edge_id', taken) }
    @model.selection.add(selected)
    Flattery.index_edges

    assert_operator edge_id(selected), :>, taken
    assert_equal [nested], Flattery.paired_edges(others.first)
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

  def ids(edges)
    edges.map { |edge| edge_id(edge) }
  end

  def all_edges
    @model.entities.edges + @group.entities.edges
  end
end
