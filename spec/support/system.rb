Capybara.enable_aria_label = true
Capybara.disable_animation = true
Capybara.default_normalize_ws = true

RSpec.configure do |config|
  config.before(type: :system) do
    driven_by :selenium, using: ENV["HEADLESS"] == "0" ? :chrome : :headless_chrome,
      screen_size: [ 1400, 900 ] do |options|
      options.add_preference("profile.password_manager_leak_detection", false)
    end
  end
end
