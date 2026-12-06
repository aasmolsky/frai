# frozen_string_literal: true

require "spec_helper"

RSpec.describe Frai::Configuration, ".default_env" do
  after { Object.send(:remove_const, :Rails) if defined?(::Rails) }

  def stub_rails(env)
    rails = Module.new
    rails.define_singleton_method(:env) { env }
    Object.const_set(:Rails, rails)
  end

  it "is production outside Rails" do
    expect(described_class.default_env).to eq("production")
  end

  it "follows Rails.env for development and test" do
    stub_rails("development")
    expect(described_class.default_env).to eq("development")

    stub_rails("test")
    expect(described_class.default_env).to eq("test")
  end

  it "treats other Rails envs as production" do
    stub_rails("staging")
    expect(described_class.default_env).to eq("production")
  end
end
