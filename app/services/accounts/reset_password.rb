module Accounts
  class ResetPassword
    def self.call(user:, password:, password_confirmation:)
      new(user:, password:, password_confirmation:).call
    end

    def initialize(user:, password:, password_confirmation:)
      @user = user
      @password = password
      @password_confirmation = password_confirmation
    end

    def call
      @user.assign_attributes(password: @password, password_confirmation: @password_confirmation)

      User.transaction do
        if @user.save(context: :password_reset)
          @user.confirm_email!
          @user.sessions.destroy_all
          @user.access_tokens.where(revoked_at: nil).update_all(revoked_at: Time.current)
          @user.access_grants.where(revoked_at: nil).update_all(revoked_at: Time.current)
        end
      end

      @user
    end
  end
end
