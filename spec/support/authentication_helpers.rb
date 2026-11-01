module AuthenticationHelpers
  def sign_in(user, password: "password")
    post session_path, params: { login: user.email_address || user.username, password: }
  end
end

module SystemAuthenticationHelpers
  def sign_in(user, password: "password")
    visit new_session_path
    fill_in "Email or username", with: user.email_address || user.username
    fill_in "Password", with: password
    click_on "Sign in"
    expect(page).to have_link("Chats")
    expect(page).to have_css("h1", text: "Habits")
  end
end

RSpec.configure do |config|
  config.include AuthenticationHelpers, type: :request
  config.include SystemAuthenticationHelpers, type: :system
end
