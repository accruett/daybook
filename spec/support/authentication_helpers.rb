module AuthenticationHelpers
  def sign_in(user, password: "password")
    post session_path, params: { login: user.email_address || user.username, password: }
  end
end

RSpec.configure do |config|
  config.include AuthenticationHelpers, type: :request
end
