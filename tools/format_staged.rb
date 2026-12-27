# frozen_string_literal: true

require 'open3'
require 'rubocop'

# Run by .githooks/pre-commit: fixes the layout of the staged Ruby files and
# stages the result. It only uses RuboCop's layout rules, because nobody looks
# at these changes before they are committed.
module FormatStaged
  RUBY_FILES = /(\.rb|\A(Gemfile|Rakefile))\z/.freeze

  module_function

  def run
    staged = git('diff', '--cached', '--name-only', '--diff-filter=ACMR', '-z').split("\0").grep(RUBY_FILES)
    # Staging these again would also commit the changes that were left out.
    partial = staged & git('diff', '--name-only', '-z').split("\0")
    warn "pre-commit: not formatted, because of unstaged changes: #{partial.join(', ')}" if partial.any?

    files = staged - partial
    changed = files.empty? ? [] : fix_layout(files)
    return if changed.empty?

    git('add', '--', *changed)
    warn "pre-commit: formatted #{changed.join(', ')}"
  end

  # Returns the files that this changed.
  def fix_layout(files)
    before = files.to_h { |file| [file, File.binread(file)] }
    options = ['--fix-layout', '--force-exclusion', '--format', 'quiet', '--out', File::NULL]
    status = RuboCop::CLI.new.run([*options, '--', *files])
    # 1 only means that there are offenses it can't fix.
    abort 'pre-commit: RuboCop failed.' if status > 1

    files.reject do |file|
      # RuboCop writes CRLF on Windows, which its own rules then reject.
      File.binwrite(file, File.binread(file).gsub("\r\n", "\n"))
      File.binread(file) == before[file]
    end
  end

  def git(*command)
    output, status = Open3.capture2('git', *command)
    abort "pre-commit: git #{command.first} failed." unless status.success?

    output.force_encoding('UTF-8')
  end
end

FormatStaged.run
