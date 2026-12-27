# frozen_string_literal: true

require 'fileutils'
require 'zip'

# Builds the .rbz that SketchUp installs: a zip holding only <name>.rb and the
# <name>/ folder. The code is shipped as it is, because Extension Warehouse
# doesn't accept obfuscated extensions.
class Package
  SHIPPED_TYPES = %w[.rb .png].freeze
  # A fixed timestamp, so that the same source always gives the same package.
  TIMESTAMP = Zip::DOSTime.utc(2000, 1, 1)

  def initialize(source:, name:)
    @source = source
    @name = name
  end

  def version
    root = File.read(File.join(@source, "#{@name}.rb"))
    root[/\.version\s*=\s*['"]([^'"]+)['"]/, 1] || raise("No version found in #{@name}.rb")
  end

  # Paths inside the package. Raises on anything unexpected in the source
  # folder, so stray files are neither shipped nor silently left out.
  def entries
    found = Dir.glob('**/*', File::FNM_DOTMATCH, base: @source)
               .select { |path| File.file?(File.join(@source, path)) }.sort
    unexpected = found.reject { |path| shippable?(path) }
    raise "Unexpected files in #{@source}: #{unexpected.join(', ')}" if unexpected.any?

    found
  end

  def write(directory)
    FileUtils.mkdir_p(directory)
    target = File.join(directory, "#{@name}-#{version}.rbz")
    FileUtils.rm_f(target)
    # Not Zip::File, which replaces the timestamps with the current time.
    Zip::OutputStream.open(target) do |zip|
      entries.each { |path| add(zip, path) }
    end
    target
  end

  private

  def shippable?(path)
    return true if path == "#{@name}.rb"

    path.start_with?("#{@name}/") && SHIPPED_TYPES.include?(File.extname(path))
  end

  def add(zip, path)
    zip.put_next_entry(Zip::Entry.new(nil, path, time: TIMESTAMP))
    zip.write(File.binread(File.join(@source, path)))
  end
end
