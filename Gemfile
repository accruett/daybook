source "https://rubygems.org"

# Bundle edge Rails instead: gem "rails", github: "rails/rails", branch: "main"
gem "rails", "~> 8.1.4"
# The modern asset pipeline for Rails [https://github.com/rails/propshaft]
gem "propshaft"
# Use postgresql as the database for Active Record
gem "pg", "~> 1.1"
# Use the Puma web server [https://github.com/puma/puma]
gem "puma", ">= 5.0"
# Use JavaScript with ESM import maps [https://github.com/rails/importmap-rails]
gem "importmap-rails"
# Hotwire's SPA-like page accelerator [https://turbo.hotwired.dev]
gem "turbo-rails"
# Hotwire's modest JavaScript framework [https://stimulus.hotwired.dev]
gem "stimulus-rails"
# Build JSON APIs with ease [https://github.com/rails/jbuilder]
gem "jbuilder"

# Use Active Model has_secure_password
# [https://guides.rubyonrails.org/active_model_basics.html#securepassword]
gem "bcrypt", "~> 3.1.7"

# Windows does not include zoneinfo files, so bundle the tzinfo-data gem
gem "tzinfo-data", platforms: %i[ windows jruby ]

# Reduces boot times through caching; required in config/boot.rb
gem "bootsnap", require: false

# Deploy this application anywhere as a Docker container [https://kamal-deploy.org]
gem "kamal", require: false

# Add HTTP asset caching/compression and X-Sendfile acceleration to Puma
# [https://github.com/basecamp/thruster/]
gem "thruster", require: false

# Use Active Storage variants
# [https://guides.rubyonrails.org/active_storage_overview.html#transforming-images]
gem "image_processing", "~> 1.2"

group :development, :test do
  # See https://guides.rubyonrails.org/debugging_rails_applications.html#debugging-with-the-debug-gem
  gem "debug", platforms: %i[ mri windows ], require: "debug/prelude"

  # Audits gems for known security defects (use config/bundler-audit.yml to ignore issues)
  gem "bundler-audit", require: false

  # Static analysis for security vulnerabilities [https://brakemanscanner.org/]
  gem "brakeman", require: false

  # Omakase Ruby styling [https://github.com/rails/rubocop-rails-omakase/]
  gem "rubocop-rails-omakase", require: false
end

group :development do
  # Use console on exceptions pages [https://github.com/rails/web-console]
  gem "web-console"
end

gem "haml-rails", "~> 3.1"

gem "rspec-rails", "~> 8.0", groups: [ :development, :test ]
gem "factory_bot_rails", "~> 6.5", groups: [ :development, :test ]
gem "faker", "~> 3.8", groups: [ :development, :test ]

gem "rubocop-rspec", "~> 3.10", groups: [ :development, :test ]
gem "rubocop-performance", "~> 1.27", groups: [ :development, :test ]
gem "haml_lint", "~> 0.78.0", groups: [ :development, :test ]

gem "shoulda-matchers", "~> 8.0", group: :test
gem "simplecov", "~> 1.3", group: :test
gem "capybara", "~> 3.40", group: :test
gem "selenium-webdriver", "~> 4.50", group: :test

gem "bullet", "~> 8.2", groups: [ :development, :test ]
gem "annotaterb", "~> 4.25", group: :development
gem "letter_opener", "~> 1.10", group: :development
gem "awesome_print", "~> 1.9", group: :development

gem "strong_migrations", "~> 2.8"

gem "doorkeeper", "~> 5.8"

gem "mcp", "~> 1.12"

gem "solid_queue", "~> 1.7"
gem "solid_cache", "~> 1.0"

gem "ruby_llm", "~> 2.1"

gem "useragent", "~> 0.16"

gem "aws-sdk-s3", "~> 1.235"
