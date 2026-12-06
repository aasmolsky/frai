# frozen_string_literal: true

# Force test env before frai loads — never inherit production from the shell or .env.
ENV["FRAI_ENV"] = "test"

require "frai"

# Generated projects define BaseTask in tasks/base_task.rb. Specs that load
# fixture tasks directly need the same conventional superclass. Defined here,
# not in the gem, so the gem does not add a top-level constant.
class BaseTask < Frai::Task; end unless defined?(::BaseTask)

RSpec.configure do |config|
  config.before { ENV["FRAI_ENV"] = "test" }
  config.after { Frai.reset! }
end
