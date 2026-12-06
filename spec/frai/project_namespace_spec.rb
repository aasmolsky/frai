# frozen_string_literal: true

require "spec_helper"
require "tmpdir"
require "fileutils"
require "frai/generators/task_generator"

RSpec.describe Frai::ProjectNamespace do
  def capture_stdout
    original = $stdout
    $stdout = StringIO.new
    yield
  ensure
    $stdout = original
  end

  describe ".for_dir" do
    it "camelizes the folder name" do
      expect(described_class.for_dir("/x/code_review")).to eq("CodeReview")
      expect(described_class.for_dir("ai")).to eq("Ai")
    end

    it "accepts hyphens as word separators" do
      expect(described_class.for_dir("/x/my-app")).to eq("MyApp")
    end

    it "rejects names that cannot be a constant" do
      expect { described_class.for_dir("/x/my app") }.to raise_error(Frai::Error, /cannot be used as a Ruby namespace/)
      expect { described_class.for_dir("/x/9lives") }.to raise_error(Frai::Error)
    end
  end

  describe ".base_prefix" do
    it "is namespaced when there is no base file yet" do
      Dir.mktmpdir do |dir|
        project = File.join(dir, "ai")
        expect(described_class.base_prefix(project, "tasks/base_task.rb")).to eq("Ai::")
      end
    end

    it "is namespaced for a base file with a module" do
      Dir.mktmpdir do |dir|
        project = File.join(dir, "ai")
        FileUtils.mkdir_p(File.join(project, "tasks"))
        File.write(File.join(project, "tasks", "base_task.rb"), "module Ai\n  class BaseTask < Frai::Task\n  end\nend\n")
        expect(described_class.base_prefix(project, "tasks/base_task.rb")).to eq("Ai::")
      end
    end

    it "is empty for a legacy project with a top-level base class" do
      Dir.mktmpdir do |dir|
        project = File.join(dir, "code_review")
        FileUtils.mkdir_p(File.join(project, "tasks"))
        File.write(File.join(project, "tasks", "base_task.rb"), "class BaseTask < Frai::Task\nend\n")
        expect(described_class.base_prefix(project, "tasks/base_task.rb")).to eq("")
      end
    end
  end

  describe "generating into a legacy project" do
    it "references the top-level BaseTask that the project defines" do
      Dir.mktmpdir do |dir|
        project = File.join(dir, "code_review")
        FileUtils.mkdir_p(File.join(project, "tasks"))
        File.write(File.join(project, "tasks", "base_task.rb"), "class BaseTask < Frai::Task\nend\n")

        Dir.chdir(project) do
          capture_stdout { Frai::Generators::TaskGenerator.new("analyze_item").generate }
          task = File.read(File.join(project, "tasks", "analyze_item", "task.rb"))
          expect(task).to include("class Task < BaseTask")
          expect(task).not_to include("CodeReview::")
        end
      end
    end
  end
end
