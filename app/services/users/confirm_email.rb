module Users
  # Confirms the email address of the user a confirmation token belongs to.
  # Returns the user, or nil when the token is invalid, expired or already used.
  class ConfirmEmail
    def self.call(token)
      new(token).call
    end

    def initialize(token)
      @token = token
    end

    def call
      user = User.find_by_token_for(:email_confirmation, @token)
      user&.confirm_email!
      user
    end
  end
end
