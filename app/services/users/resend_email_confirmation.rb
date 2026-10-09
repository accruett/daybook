module Users
  # Re-sends the confirmation email to an unconfirmed user. Does nothing for unknown or
  # already-confirmed addresses, so callers can respond the same way either way.
  class ResendEmailConfirmation
    def self.call(email_address)
      new(email_address).call
    end

    def initialize(email_address)
      @email_address = email_address
    end

    def call
      user = User.find_by(email_address: @email_address)
      return if user.nil? || user.email_confirmed?

      UsersMailer.email_confirmation(user).deliver_later
    end
  end
end
