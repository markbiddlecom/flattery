# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## What this is

Flattery is a SketchUp extension (plain Ruby, no dependencies) for unfolding 3D models into flat papercraft patterns and exporting them as SVG. The code is the stock 1.0.2 release: Andrew Stoneman's 2010 original plus compatibility fixes for SketchUp 2014 and later. `README.txt` is the end-user guide to the five toolbar tools.

## Commands

There is no build, linter or test suite. The code depends on the SketchUp Ruby API (`Sketchup`, `Geom`, `UI`), so outside SketchUp only a syntax check is possible:

```sh
for f in flattery.rb flattery/*.rb; do ruby -c "$f"; done
```

To install, copy `flattery.rb` and the `flattery/` folder into SketchUp's plugins folder, then restart SketchUp. On Windows that is `%APPDATA%\SketchUp\SketchUp <year>\SketchUp\Plugins`. That copy is separate from this checkout, so edits here have no effect in SketchUp until they are copied or loaded.

To try a change without restarting, load the edited file from SketchUp's Ruby Console:

```ruby
load '<path to this checkout>/flattery/svgexport.rb'
```

- The `require "flattery/..."` lines inside a loaded file still resolve to the installed copy, so load each changed file explicitly.
- After loading a tool file, reselect the tool from the toolbar; loading replaces its global instance.
- Don't reload `toolbar.rb`: it appends a second set of buttons to the existing toolbar.

## Architecture

`flattery.rb` registers the extension, which loads `flattery/toolbar.rb`. That file requires everything else and wires up the buttons. Everything lives in the `Flattery` module, in two styles:

- **One-shot commands** are `module_function` methods: `index_edges` (`edgepairs.rb`) and `export_svg` (`svgexport.rb`).
- **Interactive tools** are classes implementing SketchUp's Tool callbacks (`onLButtonUp`, `draw`, and so on), each with one global instance: `$unfold_tool`, `$reunite_tool`, `$tab_tool`.

**Edge IDs link the tools together.** Indexing stores an integer on each edge as the attribute `"Unfold"` / `"edge_id"`. When unfolding splits an edge, both copies keep the same ID, and `paired_edges` finds partners by matching it. The Reunite tool depends on this, and the Tab tool uses it for partner hints. Activating the Unfold tool indexes any unlabelled edges; "Index Edges" with a selection relabels the selected edges with new IDs.

**Coordinate spaces.** Entity positions are local to their containing group or component. `plane_for_entity` returns a container's plane in its parent's space, and `transformations_for_entity` maps a nested entity into the space currently being edited, returning one transformation per component instance. `Plane#transformationTo` computes the unfolding rotation.

**SVG export** works on the first selected entity, which must be a group or component; otherwise it silently writes nothing, even after the save dialog.

- It uses only the container's direct child edges and faces, not nested groups, and assumes they are coplanar: the plane comes from the first face found.
- Units are inches (SketchUp's internal unit), with a 0.125 in margin.
- Output goes into three SVG groups: `faces`, `ext_lines` (edges with exactly one face, i.e. cut lines) and `int_lines` (all other edges, i.e. fold lines).
- Faces are written as a single polygon from `face.vertices`, so holes are not represented correctly.

## Compatibility

SketchUp 2014 and later need `Sketchup::Set` where the code calls `.insert`, because Ruby's own `Set` has no such method. See `count_verticies` in `reunitetool.rb`.
