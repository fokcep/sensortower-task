require "spec_helper"
ENV["RAILS_ENV"] ||= "test"
require_relative "../config/environment"
abort("The Rails environment is running in production mode!") if Rails.env.production?
require "rspec/rails"
# Coverage must mean the same thing on a laptop and in CI. Rails only eager-loads when CI
# is set; without this line a thin suite reports lower coverage locally and the Stop hook
# goes red on code that is green in CI.
Rails.application.eager_load! unless ENV["COVERAGE"] == "false"
# Extension point for the agent: this file is human-owned, so per-gem test helpers
# (Devise::Test::IntegrationHelpers, Pundit matchers, ...) go in spec/support/<gem>.rb.
Dir[Rails.root.join("spec/support/**/*.rb")].sort.each { |f| require f }

begin
  ActiveRecord::Migration.maintain_test_schema!
rescue ActiveRecord::PendingMigrationError => e
  abort e.to_s.strip
end

RSpec.configure do |config|
  config.use_transactional_fixtures = true
  config.infer_spec_type_from_file_location!
  config.filter_rails_from_backtrace!
  config.include FactoryBot::Syntax::Methods

  # System specs (spec/system/**) drive a headless Chrome. Rails puts capybara and
  # selenium-webdriver in every new app's Gemfile; GitHub's ubuntu-24.04 runner ships Chrome.
  # This file is human-owned, so the agent cannot add a driver itself: keep it here.
  config.before(:each, type: :system) do
    driven_by :selenium, using: :headless_chrome, screen_size: [ 1400, 1400 ]
  end
end
