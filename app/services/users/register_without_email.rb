module Users
  class RegisterWithoutEmail
    def self.call(username:, password:, password_confirmation:, no_email_warning:)
      new(username:, password:, password_confirmation:, no_email_warning:).call
    end

    def initialize(username:, password:, password_confirmation:, no_email_warning:)
      @username = username
      @password = password
      @password_confirmation = password_confirmation
      @no_email_warning = no_email_warning
    end

    def call
      User.create(username: @username, name: @username, password: @password,
        password_confirmation: @password_confirmation, no_email_warning: @no_email_warning)
    end
  end
end
