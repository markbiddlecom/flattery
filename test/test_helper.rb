# frozen_string_literal: true

require 'minitest/autorun'
require 'sketchup'
require 'support/fake_model'
require 'support/fake_view'

ROOT = File.expand_path('..', __dir__)

# Shared setup: an empty model, and helpers to build and compare shapes.
class FlatteryTest < Minitest::Test
  SQUARE = [[0, 0, 0], [1, 0, 0], [1, 1, 0], [0, 1, 0]].freeze

  def setup
    @model = Sketchup.active_model = FakeModel::Model.new('Card')
    @view = FakeView.new(@model)
    UI.beeps = 0
    Sketchup.status_text = nil
  end

  private

  def add_face(points, entities = @model.entities)
    entities.add_face(points)
  end

  def find_edge(from, to, entities = @model.entities)
    from, to = [from, to].map { |point| Geom::Point3d.new(point) }
    entities.edges.find { |e| [[from, to], [to, from]].include?([e.start.position, e.end.position]) }
  end

  def select_everything
    @model.entities.each { |entity| @model.selection.add(entity) }
  end

  # Selects the whole model just for this, as a user would.
  def index_everything
    select_everything
    Flattery.index_edges
    @model.selection.clear
  end

  def edge_id(edge)
    edge.get_attribute('Unfold', 'edge_id')
  end

  # The outline from a fixed corner and in a fixed direction, so that the same
  # shape is always equal, but one with its corners in another order is not.
  def corners(shape)
    points = shape.respond_to?(:points) ? shape.points : shape
    points = points.map { |point| point.to_a.map { |n| n.round(6) + 0.0 } }
    [points, points.reverse].map { |list| list.rotate(list.index(list.min)) }.min
  end

  def assert_difference_in_redraws
    before = @view.redraws
    yield

    assert_operator @view.redraws, :>, before
  end

  def assert_shape(expected, actual)
    assert_equal corners(expected), corners(actual)
  end
end
