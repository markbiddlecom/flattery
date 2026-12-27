# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## What this is

Flattery is a SketchUp extension (plain Ruby, no dependencies) for unfolding 3D models into flat papercraft patterns and exporting them as SVG. The code started as the stock 1.0.2 release: Andrew Stoneman's 2010 original plus compatibility fixes for SketchUp 2014 and later. `README.txt` is the end-user guide to the five toolbar tools.

## Commands

Development needs Ruby 2.7 or later and Bundler. Install the tools with `bundle install`, then:

```sh
bundle exec rake         # lint, test and build
bundle exec rake lint    # RuboCop, with SketchUp's own rules (rubocop-sketchup)
bundle exec rake test    # Minitest, outside SketchUp
bundle exec rake build   # pkg/flattery-<version>.rbz
bundle exec rake hooks   # once per checkout: format Ruby files on each commit
bundle exec ruby -Itest -Itest/stubs -Isrc test/svg_export_test.rb   # one test file
```

- **Lint:** `.rubocop_todo.yml` excludes the original code, rule by rule. New files get the full rules. When cleaning up an old file, remove it from the lists there; don't add new code to them.
- **Length and complexity limits** (`Metrics` cops) don't apply to the Legacy export, so don't restructure it to satisfy them. That covers everything in `src/flattery/legacy/`, and `svgexport.rb` until it moves there.
- **Formatting:** the commit hook (`.githooks/pre-commit`) fixes the layout of staged Ruby files. VS Code, with the recommended RuboCop extension, also applies the safe style fixes on save.
- **Tests** run against a small fake of SketchUp: the API in `test/stubs`, and a model and view in `test/support`. It is an approximation, so behavior that depends on SketchUp still has to be checked in SketchUp. Extend the fake only as far as a test needs.
- **`test/golden/folded-card.svg`** is the output of the 1.0.2 exporter. The Legacy device profile must keep matching it, so don't regenerate it to make a test pass.
- **Build:** only `flattery.rb` and the `.rb` and `.png` files under `flattery/` are shipped, and anything else in `src/` stops the build. The version comes from `src/flattery.rb`. The code isn't minified or obfuscated, because [SketchUp's requirements](https://ruby.sketchup.com/file.extension_requirements.html) don't allow it.
- The extension can't use gems at run time. Those in the `Gemfile` are for development only.

To install, open the `.rbz` with **Install Extension** in SketchUp's Extension Manager. SketchUp's copy is separate from this checkout, so edits here have no effect in SketchUp until they are installed or loaded.

To try a change without restarting, load the edited file from SketchUp's Ruby Console:

```ruby
load '<path to this checkout>/src/flattery/svgexport.rb'
```

- The `Sketchup.require 'flattery/...'` lines inside a loaded file still resolve to the installed copy, so load each changed file explicitly.
- After loading a tool file, reselect the tool from the toolbar. Each click on its button starts a new instance.
- Don't reload `toolbar.rb`: it appends a second set of buttons to the existing toolbar.

## Architecture

The extension lives in `src/`. `flattery.rb` registers it, which loads `flattery/toolbar.rb`. That file requires everything else and wires up the buttons. Everything lives in the `Flattery` module, in two styles:

- **One-shot commands** are `module_function` methods: `index_edges` (`edgepairs.rb`) and `export_svg` (`svgexport.rb`).
- **Interactive tools** are classes implementing SketchUp's Tool callbacks (`onLButtonUp`, `draw`, and so on): `UnfoldTool`, `ReuniteTool` and `TabTool`. Their toolbar buttons create a new instance on each click, and stay pressed while that tool is active. Each tool has a 32x32 cursor image, `<Tool>Cursor.png`, with the tip of the arrow at (0, 0).

**Edge IDs link the tools together.** Indexing stores an integer on each edge as the attribute `"Unfold"` / `"edge_id"`. When unfolding splits an edge, both copies keep the same ID, and `paired_edges` finds partners by matching it. The Reunite tool depends on this, and the Tab tool uses it for partner hints. IDs are only assigned to selected edges, so that this doesn't visit every edge of a large model. "Index Edges" gives all of them new IDs. `UnfoldTool.start`, which the Unfold button calls, fills in only the missing ones and then clears the selection. Neither does anything without selected edges. IDs are a sequence: the model stores the last one used as `"Unfold"` / `"last_edge_id"`, and a model without it is scanned once for its highest ID.

**Coordinate spaces.** Entity positions are local to their containing group or component. `plane_for_entity` returns a container's plane in its parent's space, and `transformations_for_entity` maps a nested entity into the space currently being edited, returning one transformation per component instance. `Plane#transformation_to` computes the unfolding rotation.

**Changing the model.** Wrap changes in `Flattery.operation`, which makes them one undo step and aborts it if an error is raised. Load the extension's own files with `Sketchup.require`, without `.rb`, because Extension Warehouse encrypts them and plain `require` can't load the result.

**SVG export** works on the first selected entity, which must be a group or component; otherwise it silently writes nothing, even after the save dialog.

- It uses only the container's direct child edges and faces, not nested groups, and assumes they are coplanar: the plane comes from the first face found.
- Units are inches (SketchUp's internal unit), with a 0.125 in margin.
- Output goes into three SVG groups: `faces`, `ext_lines` (edges with exactly one face, i.e. cut lines) and `int_lines` (all other edges, i.e. fold lines).
- Faces are written as a single polygon from `face.vertices`, so holes are not represented correctly.

## Compatibility

SketchUp 2021 is the oldest supported version. It embeds Ruby 2.7, so don't use newer Ruby features. RuboCop checks against both.
