# frozen_string_literal: true

require 'sketchup'

# Stands in for the 3D view: the test says what is under the cursor, and can
# read back what a tool drew.
class FakeView
  attr_accessor :drawing_color, :line_width, :model
  attr_reader :lines, :polylines, :pick_helper, :redraws

  # The pick helper answers for whatever was last put under the cursor.
  class PickHelper
    attr_accessor :best_picked, :transformation

    def do_pick(_x, _y); end

    def picked_edge
      best_picked if best_picked.is_a?(Sketchup::Edge)
    end

    def count
      best_picked ? 1 : 0
    end

    def leaf_at(_index)
      best_picked
    end

    def transformation_at(_index)
      transformation
    end
  end

  def initialize(model)
    @model = model
    @pick_helper = PickHelper.new
    @redraws = 0
    clear_drawing
    point_at(nil)
  end

  def point_at(entity, transformation = Geom::Transformation.new)
    pick_helper.best_picked = entity
    pick_helper.transformation = transformation
  end

  def clear_drawing
    @lines = []
    @polylines = []
  end

  # Looks straight down, with screen coordinates in hundredths of an inch.
  def pickray(x, y)
    [Geom::Point3d.new(x / 100.0, y / 100.0, 10), Geom::Vector3d.new(0, 0, -1)]
  end

  def screen_coords(point)
    point
  end

  def draw2d(_mode, points)
    @lines << points
    self
  end

  def draw_polyline(*points)
    @polylines << points
    self
  end

  def invalidate
    @redraws += 1
  end
end
