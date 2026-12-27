# frozen_string_literal: true

# Copyright (c) 2010 Andrew Stoneman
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

require 'sketchup'

# Shared geometry and entity helpers.
module Flattery
  # Represents the plane given by @normal (dot) x = @distance
  class Plane
    attr_reader :normal, :distance

    def initialize(plane_array)
      @normal = Geom::Vector3d.new(plane_array.slice(0, 3))
      @distance = -plane_array[3] / @normal.length
      @normal.normalize!
    end

    def to_a
      [@normal.x, @normal.y, @normal.z, -@distance]
    end

    def intersect_line(line)
      Geom.intersect_line_plane(line, to_a)
    end

    def parallel?(other)
      @normal.parallel? other.normal
    end

    def transform!(transformation)
      origin = Geom::Point3d.new
      point = @normal.clone
      point.length = @distance
      point = origin + point
      point.transform!(transformation)
      point = origin.vector_to(point)

      @normal.transform!(transformation)
      @normal.normalize!
      @distance = point.dot(@normal)
    end

    def transformation_to(other)
      if parallel?(other)
        # TODO: If paralell but not coplanar, return a translation?  What about orientation?
        return Geom::Transformation.new
      end

      vec = @normal * other.normal
      vec.normalize!
      if vec.x.abs >= vec.y.abs && vec.x.abs >= vec.z.abs
        # solve with x=0
        px = 0

        py = ((other.normal.z * @distance) - (@normal.z * other.distance)) /
             ((@normal.y * other.normal.z) - (other.normal.y * @normal.z))

        pz = ((other.normal.y * @distance) - (@normal.y * other.distance)) /
             ((@normal.z * other.normal.y) - (other.normal.z * @normal.y))
      elsif vec.y.abs >= vec.z.abs
        # solve with y=0
        px = ((other.normal.z * @distance) - (@normal.z * other.distance)) /
             ((@normal.x * other.normal.z) - (other.normal.x * @normal.z))

        py = 0

        pz = ((other.normal.x * @distance) - (@normal.x * other.distance)) /
             ((@normal.z * other.normal.x) - (other.normal.z * @normal.x))
      else
        # solve with z=0
        px = ((other.normal.y * @distance) - (@normal.y * other.distance)) /
             ((@normal.x * other.normal.y) - (other.normal.x * @normal.y))

        py = ((other.normal.x * @distance) - (@normal.x * other.distance)) /
             ((@normal.y * other.normal.x) - (other.normal.y * @normal.x))

        pz = 0
      end

      pt = Geom::Point3d.new(px, py, pz)

      angle_transform = Geom::Transformation.new(@normal, vec * @normal, vec, Geom::Point3d.new(0, 0, 0))
      angle_transform.invert!
      angle_vector = other.normal.transform(angle_transform)
      angle = Math.atan2(angle_vector.y, angle_vector.x)

      Geom::Transformation.new(pt, vec, angle)
    end
  end

  # The tip of the arrow in the cursor images.
  CURSOR_TIP_X = 0
  CURSOR_TIP_Y = 0

  # The reason SketchUp gives a tool's onCancel for the Esc key.
  CANCELED_BY_ESCAPE = 0

  # Ruby can mislabel the encoding of this path on Windows, which breaks it for
  # user names with accents.
  FOLDER = __dir__.dup.force_encoding('UTF-8').freeze

  module_function

  # Runs the block as one undo step. Screen updates are off meanwhile, so if
  # anything goes wrong the operation must not be left open.
  def operation(model, name)
    model.start_operation(name, true)
    yield
    model.commit_operation
  rescue StandardError
    model.abort_operation
    raise
  end

  # Shows a tool's cursor: an arrow with the tool's icon below and to the right.
  # Cursors are kept, because SketchUp never releases their images.
  def show_cursor(file)
    @cursors ||= {}
    @cursors[file] ||= UI.create_cursor(File.join(FOLDER, file), CURSOR_TIP_X, CURSOR_TIP_Y)
    UI.set_cursor(@cursors[file])
  end

  # For a tool's onCancel: Esc goes back to the Select tool. SketchUp also calls
  # it for an undo, which should leave the tool active.
  def exit_tool_on_escape(reason, view)
    view.model.select_tool(nil) if reason == CANCELED_BY_ESCAPE
  end

  def vertex?(entity)
    entity.is_a?(Sketchup::Vertex)
  end

  def face?(entity)
    entity.is_a?(Sketchup::Face)
  end

  def group?(entity)
    entity.is_a?(Sketchup::Group)
  end

  def edge?(entity)
    entity.is_a?(Sketchup::Edge)
  end

  def definition?(entity)
    entity.is_a?(Sketchup::ComponentDefinition)
  end

  def instance?(entity)
    entity.is_a?(Sketchup::ComponentInstance)
  end

  def container?(entity)
    group?(entity) || definition?(entity) || instance?(entity)
  end

  def get_entities(entity)
    if group?(entity) || definition?(entity)
      entity.entities
    elsif instance?(entity)
      entity.definition.entities
    end
  end

  def plane_for_entity(entity)
    if face?(entity)
      return Plane.new(entity.plane)
    elsif container?(entity)
      get_entities(entity).each do |e|
        plane = plane_for_entity(e)
        if plane
          plane.transform!(entity.transformation)
          return plane
        end
      end
    end

    nil
  end

  # Transformation from the (posibly nested) group or component that the entity is nested in
  # into the models actively edited coordinate space.
  def transformations_for_entity(entity)
    path = entity.model.active_path || []

    parents = if group?(entity.parent)
                [entity.parent]
              elsif definition?(entity.parent)
                entity.parent.instances
              end

    path_index = path.index(entity)

    if path_index
      # puts path_index
      t = Geom::Transformation.new
      path.slice(path_index, path.length).each do |g|
        t = g.transformation.inverse * t
      end
      [t]
    elsif parents
      transformations = []
      parents.each do |p|
        transformations.concat(transformations_for_entity(p).map { |t| t * p.transformation })
      end
      transformations
    else
      t = Geom::Transformation.new
      path.each do |g|
        t = g.transformation * t
      end
      [t]
    end
  end
end
