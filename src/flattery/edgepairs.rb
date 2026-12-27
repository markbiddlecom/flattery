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

Sketchup.require 'flattery/utils'

# Edge IDs, which link the copies of an edge that unfolding splits.
#
# IDs are numbered in sequence. The model stores the last one used, so that IDs
# aren't reused, not even those of deleted edges.
module Flattery
  module_function

  # Gives every selected edge a new ID. Only the selection is indexed, so that
  # this doesn't have to visit every edge of a large model.
  def index_edges
    edges = selected_edges('Select the edges to index first.')
    label_edges(edges, last_edge_id_for(edges)) if edges
  end

  # Gives an ID to each of these edges that has none yet.
  def index_missing_edges(edges)
    missing = edges.reject { |edge| edge.get_attribute('Unfold', 'edge_id') }
    label_edges(missing, last_edge_id_for(edges)) if missing.any?
  end

  # The edges in the selection. Without any, shows the message and returns nil.
  def selected_edges(message)
    edges = nested_edges(Sketchup.active_model.selection).uniq
    return edges if edges.any?

    UI.beep
    Sketchup.set_status_text message, SB_PROMPT
    nil
  end

  # Every edge in these entities, including those in nested groups and components.
  def nested_edges(entities)
    entities.flat_map do |e|
      if edge?(e)
        [e]
      elsif container?(e)
        nested_edges(get_entities(e))
      else
        []
      end
    end
  end

  def highest_edge_id(edges)
    edges.map { |edge| edge.get_attribute('Unfold', 'edge_id') || 0 }.max || 0
  end

  # The last ID used in the model. Models indexed by Flattery 1.0.2 don't store
  # it, so they are searched for the highest one.
  def last_edge_id(model)
    model.get_attribute('Unfold', 'last_edge_id') || highest_edge_id(nested_edges(model.entities)) # rubocop:disable SketchupSuggestions/ModelEntities
  end

  # Edges pasted from another model can have higher IDs than this one has used.
  def last_edge_id_for(edges)
    [last_edge_id(edges.first.model), highest_edge_id(edges)].max
  end

  # Test with: Sketchup.active_model.selection.first.get_attribute("Unfold", "edge_id")
  def label_edges(edges, last_id)
    model = edges.first.model
    operation(model, 'Index Edges') do
      edges.each { |edge| edge.set_attribute('Unfold', 'edge_id', last_id += 1) }
      model.set_attribute('Unfold', 'last_edge_id', last_id)
    end
  end

  def paired_edges(edge, entities = nil, recursive: true)
    edge_id = edge.get_attribute('Unfold', 'edge_id')

    return nil unless edge_id

    # A partner can be in any group, not only the one being edited.
    entities ||= Sketchup.active_model.entities # rubocop:disable SketchupSuggestions/ModelEntities

    found = []

    entities.each do |e|
      if e.get_attribute('Unfold', 'edge_id') == edge_id && e != edge
        found.push(e)
      elsif recursive && container?(e)
        found.concat(paired_edges(edge, get_entities(e)))
      end
    end

    found
  end
end
