module Accounts
  class ConfirmRecoveryCodes
    def self.call(user:, code:)
      new(user:, code:).call
    end

    def initialize(user:, code:)
      @user = user
      @code = code
    end

    def call
      if @user.recovery_codes.unused.exists?(code_digest: RecoveryCode.digest(@code))
        @user.update!(recovery_codes_saved_at: Time.current)
      else
        @user.errors.add(:code, "isn't one of your codes")
      end
      @user
    end
  end
end
