# frozen_string_literal: true

require 'matrix'

# A small stand-in for the parts of the SketchUp API that the tests touch. The
# geometry really computes, but only SketchUp itself can confirm that it behaves
# the same way.
module Sketchup
  class << self
    attr_accessor :active_model
    attr_reader :registered

    def register_extension(extension, load_on_start)
      @registered = [extension, load_on_start]
    end
  end
end

class SketchupExtension
  attr_reader :name, :path
  attr_accessor :version, :description, :creator, :copyright

  def initialize(name, path)
    @name = name
    @path = path
  end
end

module UI
  class << self
    attr_accessor :save_path

    def savepanel(*)
      save_path
    end
  end
end

module Geom
  # Shared by points and vectors, which differ only in how they transform.
  class Triple
    attr_accessor :x, :y, :z

    def initialize(x = 0, y = 0, z = 0)
      @x, @y, @z = (x.is_a?(Array) ? x : [x, y, z]).map(&:to_f)
    end

    def to_a
      [x, y, z]
    end

    def transform(transformation)
      self.class.new(transformation.apply(to_a, weight))
    end

    def transform!(transformation)
      @x, @y, @z = transformation.apply(to_a, weight)
      self
    end
  end

  class Vector3d < Triple
    def weight
      0
    end

    def length
      Math.sqrt(dot(self))
    end

    def length=(value)
      scale = value / length
      @x, @y, @z = to_a.map { |n| n * scale }
    end

    def normalize!
      self.length = 1.0
      self
    end

    def reverse
      Vector3d.new(to_a.map { |n| 0.0 - n })
    end

    def dot(other)
      to_a.zip(other.to_a).sum { |a, b| a * b }
    end

    def *(other)
      Vector3d.new(Vector[*to_a].cross_product(Vector[*other.to_a]).to_a)
    end
  end

  class Point3d < Triple
    def weight
      1
    end

    def +(other)
      Point3d.new(to_a.zip(other.to_a).map(&:sum))
    end

    def vector_to(other)
      Vector3d.new(other.to_a.zip(to_a).map { |a, b| a - b })
    end
  end

  class Transformation
    attr_reader :matrix

    # Supports no arguments, a translation, or an origin and a z axis.
    def initialize(origin = [0, 0, 0], zaxis = nil)
      axes = zaxis ? axes_for(zaxis) : [[1, 0, 0], [0, 1, 0], [0, 0, 1]]
      columns = axes.map { |axis| [*axis.to_a, 0] } << [*origin.to_a, 1]
      @matrix = Matrix.columns(columns).map(&:to_f)
    end

    def *(other)
      dup.tap { |result| result.matrix = matrix * other.matrix }
    end

    def invert!
      self.matrix = matrix.inverse
      self
    end

    def apply(triple, weight)
      (matrix * Vector[*triple, weight]).to_a.first(3)
    end

    protected

    attr_writer :matrix

    private

    # The arbitrary axis algorithm: x and y are derived from z alone.
    def axes_for(zaxis)
      z = Vector3d.new(zaxis.to_a).normalize!
      near_vertical = z.x.abs < 1.0 / 64 && z.y.abs < 1.0 / 64
      x = (Vector3d.new(near_vertical ? [0, 1, 0] : [0, 0, 1]) * z).normalize!
      [x, z * x, z]
    end
  end
end
