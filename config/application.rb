require_relative "boot"

require "rails"
# Pick the frameworks you want:
require "active_model/railtie"
require "active_job/railtie"
require "active_record/railtie"
require "active_storage/engine"
require "action_controller/railtie"
require "action_mailer/railtie"
# require "action_mailbox/engine"
# require "action_text/engine"
require "action_view/railtie"
# require "action_cable/engine"
# require "rails/test_unit/railtie"

# Require the gems listed in Gemfile, including any gems
# you've limited to :test, :development, or :production.
Bundler.require(*Rails.groups)

module Daybook
  class Application < Rails::Application
    # Initialize configuration defaults for originally generated Rails version.
    config.load_defaults 8.1

    # Please, add to the `ignore` list any other `lib` subdirectories that do
    # not contain `.rb` files, or that should not be reloaded or eager loaded.
    # Common ones are `templates`, `generators`, or `middleware`, for example.
    config.autoload_lib(ignore: %w[assets tasks])

    # Configuration for the application, engines, and railties goes here.
    #
    # These settings can be overridden in specific environments using the files
    # in config/environments, which are processed later.
    #
    config.time_zone = "Mumbai"
    config.beginning_of_week = :monday
    config.cache_store = :solid_cache_store
    config.active_job.queue_adapter = :solid_queue
    config.active_job.log_arguments = false
    config.solid_queue.connects_to = { database: { writing: :queue } }
    config.action_mailer.delivery_job = "MailDeliveryJob"
    config.active_storage.variant_processor = :disabled
    # config.eager_load_paths << Rails.root.join("extras")

    config.generators do |g|
      g.template_engine :haml
    end

    # Don't generate system test files.
    config.generators.system_tests = nil
  end
end
