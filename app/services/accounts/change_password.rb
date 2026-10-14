module Accounts
  class ChangePassword
    def self.call(user:, session:, password_challenge:, password:, password_confirmation:)
      new(user:, session:, password_challenge:, password:, password_confirmation:).call
    end

    def initialize(user:, session:, password_challenge:, password:, password_confirmation:)
      @user = user
      @session = session
      @password_challenge = password_challenge.to_s
      @password = password
      @password_confirmation = password_confirmation
    end

    def call
      @user.assign_attributes(
        password_challenge: @password_challenge,
        password: @password,
        password_confirmation: @password_confirmation
      )

      User.transaction do
        if @user.save(context: :password_change)
          @user.sessions.where.not(id: @session.id).destroy_all
          @user.access_tokens.where(revoked_at: nil).update_all(revoked_at: Time.current)
          @user.access_grants.where(revoked_at: nil).update_all(revoked_at: Time.current)
        end
      end

      @user
    end
  end
end
