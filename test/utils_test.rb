# frozen_string_literal: true

require 'test_helper'
require 'flattery/utils'

class PlaneTest < FlatteryTest
  # Pairs of planes whose shared line runs mostly along x, y and z in turn, as
  # the code solves each case separately.
  PAIRS = {
    'along x' => [[0.1, 1, 0.3, -2], [0, -0.2, 1, 1.5]],
    'along y' => [[1, 0.1, 0.2, -1], [0.3, 0, 1, 2]],
    'along z' => [[1, 0.2, 0.1, 3], [-0.4, 1, 0, -2]],
    'more than a right angle' => [[0, 0, 1, 0], [1, 0, -1, -1]]
  }.freeze

  PAIRS.each do |name, (from, to)|
    define_method("test_unfolding_lays_one_plane_on_the_other_#{name.tr(' ', '_')}") do
      one, other = [from, to].map { |array| Flattery::Plane.new(array) }
      turn = one.transformation_to(other)

      assert_equal other.normal, one.normal.transform(turn)
      points_on(one).each { |point| assert_on_plane other, point.transform(turn) }
    end

    define_method("test_unfolding_leaves_the_fold_in_place_#{name.tr(' ', '_')}") do
      one, other = [from, to].map { |array| Flattery::Plane.new(array) }
      turn = one.transformation_to(other)

      points_on(one).each do |point|
        fold = Geom.intersect_line_plane([point, across(one, other)], other.to_a)

        assert_equal fold, fold.transform(turn)
      end
    end
  end

  def test_parallel_planes_are_left_alone
    turn = Flattery::Plane.new([0, 0, 1, 0]).transformation_to(Flattery::Plane.new([0, 0, 1, -3]))

    assert_equal Geom::Point3d.new(1, 2, 3), Geom::Point3d.new(1, 2, 3).transform(turn)
  end

  def test_the_plane_is_normalized
    plane = Flattery::Plane.new([0, 0, 2, -6])

    assert_equal [0, 0, 1, -3], plane.to_a
    assert_in_delta 3, plane.distance
  end

  def test_a_plane_can_be_moved_and_turned
    plane = Flattery::Plane.new([0, 0, 1, -1])
    move = Geom::Transformation.new([0, 0, 2])
    turn = Geom::Transformation.new(Geom::Point3d.new, Geom::Vector3d.new(0, 1, 0), Math::PI / 2)
    plane.transform!(turn * move)

    assert_equal Geom::Vector3d.new(1, 0, 0), plane.normal
    assert_in_delta 3, plane.distance
  end

  private

  def points_on(plane)
    [[0, 0, 0], [2, 1, 0], [-1, 3, 2]].map do |start|
      Geom.intersect_line_plane([Geom::Point3d.new(start), plane.normal], plane.to_a)
    end
  end

  # A direction within the first plane that leads to the fold.
  def across(one, other)
    (one.normal * other.normal) * one.normal
  end

  def assert_on_plane(plane, point)
    assert_in_delta plane.distance, plane.normal.dot(point), 1e-9
  end
end

class EntityHelpersTest < FlatteryTest
  def test_a_group_has_the_plane_of_its_first_face_in_the_parents_space
    group = @model.entities.add_group(add_face(SQUARE))
    group.transform!(Geom::Transformation.new([0, 0, 4]))
    outer = @model.entities.add_group(group)
    outer.transform!(Geom::Transformation.new([0, 0, 1]))

    assert_in_delta 5, Flattery.plane_for_entity(outer).distance
  end

  def test_something_without_a_face_has_no_plane
    edge = @model.entities.add_line([0, 0, 0], [1, 0, 0])

    assert_nil Flattery.plane_for_entity(edge)
    assert_nil Flattery.plane_for_entity(@model.entities.add_group)
  end

  def test_a_nested_edge_maps_to_the_model
    inner = @model.entities.add_group(add_face(SQUARE))
    inner.transform!(Geom::Transformation.new([1, 0, 0]))
    outer = @model.entities.add_group(inner)
    outer.transform!(Geom::Transformation.new([0, 5, 0]))

    assert_equal [[1, 5, 0]], origins(inner.entities.edges.first)
  end

  def test_an_edge_in_a_component_maps_to_every_copy
    definition = FakeModel::ComponentDefinition.new(@model)
    add_face(SQUARE, definition.entities)
    [[1, 0, 0], [0, 2, 0]].each { |at| @model.entities.add_instance(definition, Geom::Transformation.new(at)) }

    assert_equal [[1, 0, 0], [0, 2, 0]], origins(definition.entities.edges.first)
  end

  def test_an_edge_in_the_group_being_edited_is_already_in_place
    group = @model.entities.add_group(add_face(SQUARE))
    group.transform!(Geom::Transformation.new([3, 0, 0]))
    @model.active_path = [group]

    assert_equal [[0, 0, 0]], origins(group.entities.edges.first)
  end

  private

  def origins(entity)
    Flattery.transformations_for_entity(entity).map { |t| Geom::Point3d.new.transform(t).to_a }
  end
end
