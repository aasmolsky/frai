# frozen_string_literal: true

module Frai
  # Namespace for the generated base classes of a project (BaseTask, BaseAgent,
  # BasePipeline). Derived from the project folder name: `code_review` and
  # `code-review` both give `CodeReview`, so `CodeReview::BaseTask`.
  #
  # Keeps the project from defining top-level constants that can clash with a
  # host application (for example Rails' `Application`).
  module ProjectNamespace
    module_function

    # @param dir [String] project directory
    # @return [String] e.g. "CodeReview"
    # @raise [Frai::Error] when the folder name cannot be a Ruby constant
    def for_dir(dir)
      name      = File.basename(File.expand_path(dir))
      namespace = name.split(/[_-]/).map(&:capitalize).join

      return namespace if namespace.match?(/\A[A-Z][A-Za-z0-9]*\z/)

      raise Frai::Error,
        "Project folder #{name.inspect} cannot be used as a Ruby namespace. " \
        "Use letters, digits, underscores and hyphens, starting with a letter."
    end

    # Prefix for references to a base class in generated code.
    #
    # Projects created before namespacing define a top-level base class in
    # their base file (for example `class BaseTask` in tasks/base_task.rb).
    # New code must reference that class without a prefix, otherwise it fails
    # with NameError. Namespaced projects get "CodeReview::".
    #
    # @param dir [String] project directory
    # @param base_file [String] e.g. "tasks/base_task.rb"
    # @return [String] "" or "CodeReview::"
    def base_prefix(dir, base_file)
      path = File.join(File.expand_path(dir), base_file)
      return "" if File.exist?(path) && File.read(path).match?(/^class Base\w+/)

      "#{for_dir(dir)}::"
    end
  end
end
