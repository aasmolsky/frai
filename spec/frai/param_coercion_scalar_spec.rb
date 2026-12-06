# frozen_string_literal: true

require "spec_helper"

RSpec.describe Frai::ParamCoercion, ".parse_as with scalar types" do
  it "converts integer strings" do
    expect(described_class.parse_as("42", Integer)).to eq(42)
    expect(described_class.parse_as("-7", Integer)).to eq(-7)
  end

  it "keeps non-integer strings so validation can report them" do
    expect(described_class.parse_as("4x2", Integer)).to eq("4x2")
  end

  it "converts float strings" do
    expect(described_class.parse_as("3.5", Float)).to eq(3.5)
    expect(described_class.parse_as("2", Float)).to eq(2.0)
  end

  it "converts boolean strings" do
    expect(described_class.parse_as("true", TrueClass)).to be(true)
    expect(described_class.parse_as("false", FalseClass)).to be(false)
    expect(described_class.parse_as("yes", TrueClass)).to eq("yes")
  end
end
