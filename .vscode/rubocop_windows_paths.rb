# frozen_string_literal: true

require 'rubocop/lsp/server'

# Loaded by the RuboCop extension only, see settings.json. On Windows, RuboCop's
# language server turns file:///C:/folder into /C:/folder. That matches none of
# the paths in .rubocop.yml, so excluded files got warnings in the editor.
module RuboCopWindowsPaths
  private

  def convert_file_uri_to_path(uri)
    path = super.sub(%r{\A/(?=[a-z]:)}i, '')
    # VS Code can also use another case for the drive letter than RuboCop does.
    drive = Dir.pwd[/\A[a-z]:/i]
    drive && path.downcase.start_with?(drive.downcase) ? path.sub(/\A../, drive) : path
  end
end

RuboCop::LSP::Routes.prepend(RuboCopWindowsPaths)
