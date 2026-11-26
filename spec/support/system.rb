# Capybara 3.40 clears storage with origin "*", which Chrome 158 rejects; remove when fixed.
module ClearCookiesOnReset
  def execute_cdp(cmd, **args)
    if cmd == "Storage.clearDataForOrigin" && args[:origin] == "*"
      super("Storage.clearCookies")
    else
      super
    end
  end
end

Capybara::Selenium::Driver::ChromeDriver.prepend(ClearCookiesOnReset)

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
