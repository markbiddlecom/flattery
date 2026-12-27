# frozen_string_literal: true

require 'sketchup'

# Just enough of a SketchUp model to unfold, reunite and add tabs. As in
# SketchUp, grouping a face copies any edge it shares with a face left behind,
# attributes included, and exploding a group merges edges that coincide.
# Not modeled: splitting of geometry that crosses, and undoing an operation.
module FakeModel
  Material = Struct.new(:color)
  Vertex = Struct.new(:position)

  # Entities can store values, and so can the model itself.
  module Attributes
    def get_attribute(dictionary, key)
      attributes[[dictionary, key]]
    end

    def set_attribute(dictionary, key, value)
      attributes[[dictionary, key]] = value
    end

    def attributes
      @attributes ||= {}
    end
  end

  # What all entities have in common.
  class Entity
    include Attributes

    attr_accessor :parent

    def model
      parent.model
    end
  end

  class Edge < Entity
    attr_accessor :start, :end, :faces

    def initialize(from, to)
      super()
      @start = from
      @end = to
      @faces = []
    end

    def line
      [start.position, start.position.vector_to(self.end.position)]
    end

    def length
      line[1].length
    end

    def joins?(one, other)
      [start, self.end] == [one, other] || [start, self.end] == [other, one]
    end

    def reversed_in?(face)
      face.vertices[(face.vertices.index { |v| v.equal?(start) } + 1) % face.vertices.length] != self.end
    end

    def copy
      Edge.new(start, self.end).tap { |edge| edge.attributes.merge!(attributes) }
    end
  end

  class Face < Entity
    attr_accessor :vertices, :edges, :material

    def initialize(vertices, edges)
      super()
      @vertices = vertices
      @edges = edges
    end

    def points
      vertices.map(&:position)
    end

    def normal
      a, b, c = points
      (a.vector_to(b) * b.vector_to(c)).normalize!
    end

    def plane
      [*normal.to_a, -normal.dot(points.first)]
    end
  end

  # The shared contents of a group or of all copies of a component.
  class ComponentDefinition < Entity
    attr_reader :entities, :instances

    def initialize(model)
      super()
      @parent = model
      @entities = Entities.new(self)
      @instances = []
    end
  end

  # A definition placed in the model. In SketchUp a group is not a kind of
  # component instance, so both get this instead of inheriting from each other.
  module Placed
    attr_reader :definition
    attr_accessor :transformation

    def initialize(definition, transformation = Geom::Transformation.new)
      super()
      @definition = definition
      @transformation = transformation
      definition.instances << self
    end

    def transform!(transformation)
      self.transformation = transformation * self.transformation
      self
    end
  end

  class ComponentInstance < Entity
    include Placed
  end

  class Group < Entity
    include Placed

    def entities
      definition.entities
    end

    def explode
      parent.entities.absorb(self)
    end
  end

  class Entities
    include Enumerable

    attr_reader :parent

    def initialize(parent)
      @parent = parent
      @items = []
    end

    def model
      parent.model
    end

    # Iterates over a copy, because the tools change the list as they go.
    def each(&block)
      @items.dup.each(&block)
    end

    def faces
      grep(Face)
    end

    def edges
      grep(Edge)
    end

    def add(entity)
      entity.parent = parent
      @items << entity
      entity
    end

    def clear!
      @items.clear
      @loose = nil
    end

    def add_line(from, to)
      edge_between(vertex_at(from), vertex_at(to))
    end

    def add_face(points)
      points = points.map { |point| Geom::Point3d.new(point.to_a) }
      # SketchUp raises this too.
      raise ArgumentError, 'Duplicate points in array' if points.combination(2).any? { |a, b| a == b }

      corners = points.map { |point| vertex_at(point) }
      face = Face.new(corners, corners.zip(corners.rotate).map { |ends| edge_between(*ends) })
      face.edges.each { |edge| edge.faces << face }
      add(face)
    end

    def add_instance(definition, transformation)
      add(ComponentInstance.new(definition, transformation))
    end

    def add_group(*entities)
      group = add(Group.new(ComponentDefinition.new(model)))
      members = entities.flat_map { |item| item.is_a?(Enumerable) ? item.to_a : [item] }
      moved = members + edges_leaving_with(members.grep(Face))
      @items.reject! { |item| moved.any? { |other| other.equal?(item) } }
      group.entities.take(moved, Geom::Transformation.new)
      group
    end

    # Takes over the contents of a group in this list.
    def absorb(group)
      @items.reject! { |item| item.equal?(group) }
      take(group.entities.to_a, group.transformation)
    end

    def take(items, transformation)
      faces, others = items.partition { |item| item.is_a?(Face) }
      edges, containers = others.partition { |item| item.is_a?(Edge) }
      kept = edges.to_h { |edge| [edge, take_edge(edge, transformation)] }.compare_by_identity
      faces.each { |face| take_face(face, transformation, edges, kept) }
      containers.each { |container| add(container.transform!(transformation)) }
      (faces + kept.values + containers).uniq(&:object_id)
    end

    private

    def vertex_at(point)
      point = Geom::Point3d.new(point.to_a)
      edges.flat_map { |edge| [edge.start, edge.end] }.find { |v| v.position == point } ||
        @loose&.find { |v| v.position == point } ||
        Vertex.new(point).tap { |vertex| (@loose ||= []) << vertex }
    end

    def edge_between(from, to)
      edges.find { |edge| edge.joins?(from, to) } || add(Edge.new(from, to))
    end

    # Edges used only by these faces go with them. Shared ones are copied.
    def edges_leaving_with(faces)
      faces.flat_map(&:edges).uniq(&:object_id).map do |edge|
        leaving, staying = edge.faces.partition { |face| faces.any? { |other| other.equal?(face) } }
        next edge if staying.empty?

        edge.faces = staying
        edge.copy.tap do |copy|
          copy.faces = leaving
          leaving.each { |face| face.edges = face.edges.map { |e| e.equal?(edge) ? copy : e } }
        end
      end
    end

    # Returns the edge that is left: this one, or one already in its place.
    def take_edge(edge, transformation)
      from, to = [edge.start, edge.end].map { |v| vertex_at(v.position.transform(transformation)) }
      existing = edges.find { |other| other.joins?(from, to) }
      return existing.tap { existing.faces += edge.faces } if existing

      edge.start = from
      edge.end = to
      add(edge)
    end

    def take_face(face, transformation, edges, kept)
      face.vertices = face.points.map { |point| vertex_at(point.transform(transformation)) }
      face.edges = face.edges.map { |edge| edges.include?(edge) ? kept.fetch(edge) : edge }
      add(face)
    end
  end

  class Selection
    include Enumerable

    attr_reader :model

    def initialize(model, items = [])
      @model = model
      @items = items.dup
    end

    def each(&block)
      @items.dup.each(&block)
    end

    def empty?
      @items.empty?
    end

    def contains?(entity)
      @items.any? { |item| item.equal?(entity) }
    end

    def add(entity)
      @items << entity unless contains?(entity)
    end

    def toggle(entity)
      contains?(entity) ? @items.delete(entity) : @items << entity
    end

    def clear
      @items.clear
    end
  end

  Tools = Struct.new(:active_tool)

  class Model
    include Attributes

    attr_accessor :title, :active_path, :tool
    attr_reader :entities, :selection, :operations

    def initialize(title = '')
      @title = title
      @entities = Entities.new(self)
      @selection = Selection.new(self)
      @operations = []
    end

    def model
      self
    end

    def bounds
      Geom::BoundingBox.new.add(entities.edges.flat_map { |edge| [edge.start.position, edge.end.position] })
    end

    def active_entities
      active_path ? active_path.last.entities : entities
    end

    def tools
      Tools.new(tool)
    end

    def select_tool(tool)
      self.tool = tool
    end

    def start_operation(name, *)
      operations << [name, :open]
    end

    def commit_operation
      operations.last[1] = :committed
    end

    def abort_operation
      operations.last[1] = :aborted
    end
  end
end

# The extension recognizes entities by their class.
module Sketchup
  Vertex = FakeModel::Vertex
  Edge = FakeModel::Edge
  Face = FakeModel::Face
  Group = FakeModel::Group
  ComponentDefinition = FakeModel::ComponentDefinition
  ComponentInstance = FakeModel::ComponentInstance
end
