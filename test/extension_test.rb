# frozen_string_literal: true

require 'test_helper'

class ExtensionTest < Minitest::Test
  def test_the_extension_registers_and_points_at_a_real_file
    load File.join(ROOT, 'src/flattery.rb')
    extension, load_on_start = Sketchup.registered

    assert_equal 'Flattery', extension.name
    assert_match(/\A\d+\.\d+\.\d+\z/, extension.version)
    assert load_on_start
    assert_path_exists File.join(ROOT, 'src', extension.path)
  end

  def test_every_toolbar_icon_exists
    icons = File.read(File.join(ROOT, 'src/flattery/toolbar.rb')).scan(/_icon = "([^"]+)"/).flatten

    refute_empty icons
    icons.uniq.each { |icon| assert_path_exists File.join(ROOT, 'src/flattery', icon) }
  end
end
