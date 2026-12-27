# frozen_string_literal: true

require 'sketchup'

# Just enough of a SketchUp model to hold flat patterns.
module FakeModel
  Color = Struct.new(:red, :green, :blue)
  Material = Struct.new(:color)
  Vertex = Struct.new(:position)

  Edge = Struct.new(:start, :end, :faces) do
    def typename
      'Edge'
    end
  end

  Face = Struct.new(:vertices, :plane, :material) do
    def typename
      'Face'
    end
  end

  Group = Struct.new(:entities, :transformation) do
    def typename
      'Group'
    end
  end

  Model = Struct.new(:selection, :title)

  # A group of faces in the z = 0 plane. Each face is a hash with :points, and
  # optionally :color. Faces that use the same two points share an edge.
  def self.group(faces, offset: [0, 0, 0])
    vertices = Hash.new { |all, point| all[point] = Vertex.new(Geom::Point3d.new(*point, 0)) }
    edges = {}
    built = faces.map { |face| build_face(face, vertices, edges) }
    Group.new(built + edges.values, Geom::Transformation.new(offset))
  end

  def self.build_face(spec, vertices, edges)
    corners = spec[:points].map { |point| vertices[point] }
    face = Face.new(corners, [0.0, 0.0, 1.0, 0.0], material(spec[:color]))
    corners.zip(corners.rotate).each { |ends| edge_between(ends, edges).faces << face }
    face
  end

  def self.edge_between(ends, edges)
    edges[ends.map(&:object_id).sort] ||= Edge.new(*ends, [])
  end

  def self.material(color)
    Material.new(Color.new(*color)) if color
  end
  private_class_method :build_face, :edge_between, :material
end
