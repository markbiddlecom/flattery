# frozen_string_literal: true

require 'test_helper'
require 'tmpdir'
require_relative '../tools/package'

class PackageTest < Minitest::Test
  def setup
    @package = Package.new(source: File.join(ROOT, 'src'), name: 'flattery')
  end

  def test_the_package_holds_the_source_files_unchanged
    Dir.mktmpdir do |dir|
      path = @package.write(dir)

      assert_equal "flattery-#{@package.version}.rbz", File.basename(path)
      assert_equal source_files, contents(path)
    end
  end

  def test_the_same_source_gives_the_same_package
    Dir.mktmpdir do |dir|
      first = File.binread(@package.write(dir))

      assert_equal first, File.binread(@package.write(dir))
    end
  end

  # Otherwise the test above only fails when the clock ticks between its builds.
  def test_every_file_has_the_same_fixed_date
    Dir.mktmpdir do |dir|
      dates = Zip::File.open(@package.write(dir)) { |zip| zip.map { |entry| entry.time.strftime('%F %T') } }

      assert_equal ['2000-01-01 00:00:00'], dates.uniq
    end
  end

  def test_unexpected_files_stop_the_build
    Dir.mktmpdir do |dir|
      FileUtils.cp_r(File.join(ROOT, 'src/.'), dir)
      File.write(File.join(dir, 'flattery/notes.txt'), '')
      error = assert_raises(RuntimeError) { Package.new(source: dir, name: 'flattery').entries }

      assert_includes error.message, 'flattery/notes.txt'
    end
  end

  private

  def source_files
    Dir.chdir(File.join(ROOT, 'src')) do
      Dir['flattery.rb', 'flattery/*'].to_h { |file| [file, File.binread(file)] }
    end
  end

  def contents(path)
    Zip::File.open(path) do |zip|
      zip.to_h { |entry| [entry.name, zip.read(entry).b] }
    end
  end
end
