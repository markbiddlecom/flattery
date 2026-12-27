# frozen_string_literal: true

require 'test_helper'
require 'fake_model'
require 'tmpdir'
require 'flattery/svgexport'

# Pins down the SVG that Flattery 1.0.2 writes. The Legacy device profile has to
# keep producing exactly this.
class SvgExportTest < Minitest::Test
  # A 2 x 1 in rectangle folded down the middle, with only one half painted.
  FOLDED_CARD = [
    { points: [[0, 0], [1, 0], [1, 1], [0, 1]], color: [10, 120, 60] },
    { points: [[1, 0], [2, 0], [2, 1], [1, 1]] }
  ].freeze

  def test_a_group_matches_the_golden_file
    golden = File.read(File.join(ROOT, 'test/golden/folded-card.svg'))

    assert_equal golden, export(FakeModel.group(FOLDED_CARD, offset: [5, 3, 0]))
  end

  def test_only_the_first_selected_item_is_exported
    first = FakeModel.group(FOLDED_CARD)

    assert_equal export(first), export(first, FakeModel.group(FOLDED_CARD, offset: [9, 9, 0]))
  end

  def test_a_selection_that_is_not_a_group_writes_no_file
    face = FakeModel.group(FOLDED_CARD).entities.first

    assert_nil export(face)
  end

  private

  def export(*selection)
    Dir.mktmpdir do |dir|
      UI.save_path = File.join(dir, 'out.svg')
      Sketchup.active_model = FakeModel::Model.new(selection, 'Card')
      Flattery.export_svg
      File.read(UI.save_path) if File.exist?(UI.save_path)
    end
  end
end
