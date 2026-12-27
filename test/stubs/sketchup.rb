# frozen_string_literal: true

require 'matrix'
require 'set'

# A small stand-in for the parts of the SketchUp API that the tests touch. The
# geometry really computes, but only SketchUp itself can confirm that it behaves
# the same way.

GL_LINES = 1
MF_UNCHECKED = 0
MF_CHECKED = 8
SB_PROMPT = 0
SB_VCB_VALUE = 2
CONSTRAIN_MODIFIER_KEY = 4
VK_CONTROL = 17

module Sketchup
  Color = Struct.new(:red, :green, :blue)

  class << self
    attr_accessor :active_model, :status_text
    attr_reader :registered

    def register_extension(extension, load_on_start)
      @registered = [extension, load_on_start]
    end

    def set_status_text(text, position = SB_PROMPT)
      self.status_text = text if position == SB_PROMPT
    end

    def require(path)
      Kernel.require(path)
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
  # A toolbar button: the block runs when it is clicked.
  class Command
    attr_accessor :small_icon, :large_icon, :tooltip, :status_bar_text, :menu_text
    attr_reader :name

    def initialize(name, &block)
      @name = name
      @block = block
    end

    def set_validation_proc(&block)
      @validation = block
    end

    def state
      @validation.call
    end

    def click
      @block.call
    end
  end

  class Toolbar
    attr_reader :name, :commands

    def initialize(name)
      @name = name
      @commands = []
    end

    def add_item(command)
      @commands << command
    end

    def show; end
  end

  class << self
    attr_accessor :save_path, :save_suggestion, :beeps, :cursor

    def savepanel(_title, _directory, filename)
      self.save_suggestion = filename
      save_path
    end

    # The ID is the image and hotspot itself, so that tests can look at them.
    def create_cursor(path, hot_x, hot_y)
      cursors << [path, hot_x, hot_y]
      cursors.last
    end

    def cursors
      @cursors ||= []
    end

    def set_cursor(id) # rubocop:disable Naming/AccessorMethodName, Naming/PredicateMethod
      self.cursor = id
      true
    end

    def beep
      self.beeps = beeps.to_i + 1
    end

    def toolbar(name)
      toolbars[name] ||= Toolbar.new(name)
    end

    def toolbars
      @toolbars ||= {}
    end
  end
end

# Lengths are plain numbers of inches here.
class Numeric
  def to_l
    self
  end
end

class String
  def to_l
    Float(self)
  end
end

module Geom
  TOLERANCE = 0.001

  # Lines are [point, vector] and planes are [a, b, c, d], as in SketchUp.
  def self.intersect_line_plane(line, plane)
    point, direction = line
    normal = Vector3d.new(plane.first(3))
    along = normal.dot(direction)
    return if along.abs < 1e-10

    distance = -(normal.dot(point) + plane[3]) / along
    Point3d.new(point.to_a.zip(direction.to_a).map { |p, d| p + (d * distance) })
  end

  # Shared by points and vectors, which differ only in how they transform.
  class Triple
    attr_accessor :x, :y, :z

    def initialize(x = 0, y = 0, z = 0)
      @x, @y, @z = (x.is_a?(Array) ? x : [x, y, z]).map(&:to_f)
    end

    def to_a
      [x, y, z]
    end

    def ==(other)
      other.instance_of?(self.class) && to_a.zip(other.to_a).all? { |a, b| (a - b).abs < TOLERANCE }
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

    def normalize
      dup.normalize!
    end

    def reverse
      Vector3d.new(to_a.map { |n| 0.0 - n })
    end

    def reverse!
      @x, @y, @z = reverse.to_a
      self
    end

    def dot(other)
      to_a.zip(other.to_a).sum { |a, b| a * b }
    end

    def *(other)
      Vector3d.new(Vector[*to_a].cross_product(Vector[*other.to_a]).to_a)
    end

    def parallel?(other)
      (normalize * other.normalize).length < TOLERANCE
    end
  end

  class Point3d < Triple
    def weight
      1
    end

    def +(other)
      Point3d.new(to_a.zip(other.to_a).map(&:sum))
    end

    def -(other)
      other.vector_to(self)
    end

    def vector_to(other)
      Vector3d.new(other.to_a.zip(to_a).map { |a, b| a - b })
    end

    def distance_to_line(line)
      ((self - line[0]) * line[1].normalize).length
    end
  end

  class BoundingBox
    attr_reader :points

    def initialize
      @points = []
    end

    def add(*points)
      @points.concat(points.flatten)
      self
    end

    def min
      Point3d.new(points.map(&:to_a).transpose.map(&:min))
    end

    def max
      Point3d.new(points.map(&:to_a).transpose.map(&:max))
    end
  end

  class Transformation
    attr_reader :matrix

    # Takes the same arguments as SketchUp: nothing, a translation, an origin
    # and z axis, a point, axis and angle, or three axes and an origin.
    def initialize(*args)
      columns =
        case args.length
        when 0, 1 then [[1, 0, 0], [0, 1, 0], [0, 0, 1], args.fetch(0, [0, 0, 0])]
        when 2 then [*axes_for(args[1]), args[0]]
        when 3 then rotation(*args)
        when 4 then args
        end
      rows = columns.zip([0, 0, 0, 1]).map { |column, last| [*column.to_a, last] }
      @matrix = Matrix.columns(rows).map(&:to_f)
    end

    def *(other)
      case other
      when Transformation then dup.tap { |result| result.matrix = matrix * other.matrix }
      when Array then Point3d.new(other).transform(self)
      else other.transform(self)
      end
    end

    def inverse
      dup.invert!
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

    # Rodrigues' formula, applied to each axis and to the origin.
    def rotation(point, axis, angle)
      axis = Vector[*axis.normalize.to_a]
      turn = lambda do |v|
        (v * Math.cos(angle)) + (axis.cross_product(v) * Math.sin(angle)) +
          (axis * axis.inner_product(v) * (1 - Math.cos(angle)))
      end
      center = Vector[*point.to_a]
      axes = [[1, 0, 0], [0, 1, 0], [0, 0, 1]].map { |unit| turn.call(Vector[*unit]) }
      [*axes, center - turn.call(center)]
    end
  end
end
