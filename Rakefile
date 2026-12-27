# frozen_string_literal: true

require 'rake/clean'
require 'rake/testtask'
require 'rubocop/rake_task'
require_relative 'tools/package'

CLOBBER.include('pkg')

RuboCop::RakeTask.new(:lint)

Rake::TestTask.new(:test) do |t|
  t.libs = %w[test test/stubs src]
  t.pattern = 'test/**/*_test.rb'
  t.warning = false
end

desc 'Build the installable extension, pkg/flattery-<version>.rbz'
task :build do
  puts "Built #{Package.new(source: 'src', name: 'flattery').write('pkg')}"
end

desc 'Format Ruby files automatically on each commit'
task :hooks do
  sh 'git config core.hooksPath .githooks'
end

desc 'Lint, test and build'
task default: %i[lint test build]
