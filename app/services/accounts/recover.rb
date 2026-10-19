module Accounts
  class Recover
    def self.call(username:, code:, password:, password_confirmation:)
      new(username:, code:, password:, password_confirmation:).call
    end

    def initialize(username:, code:, password:, password_confirmation:)
      @username = username.to_s
      @code = code
      @password = password
      @password_confirmation = password_confirmation
    end

    def call
      user = User.no_email.find_by(username: @username)
      recovery_code = user&.recovery_codes&.unused&.find_by(code_digest: RecoveryCode.digest(@code))

      if recovery_code.nil?
        user = User.new(username: @username)
        user.errors.add(:base, "That username and code don't match")
        return user
      end

      user.assign_attributes(password: @password, password_confirmation: @password_confirmation)

      User.transaction do
        if user.save(context: :password_reset)
          recovery_code.update!(used_at: Time.current)
          user.sessions.destroy_all
          user.access_tokens.where(revoked_at: nil).update_all(revoked_at: Time.current)
          user.access_grants.where(revoked_at: nil).update_all(revoked_at: Time.current)
        end
      end

      user
    end
  end
end
