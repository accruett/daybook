module Accounts
  class GenerateRecoveryCodes
    def self.call(user)
      new(user).call
    end

    def initialize(user)
      @user = user
    end

    def call
      codes = Array.new(RecoveryCode::COUNT) { RecoveryCode.generate }

      User.transaction do
        @user.recovery_codes.delete_all
        codes.each { |code| @user.recovery_codes.create!(code_digest: RecoveryCode.digest(code)) }
      end

      codes
    end
  end
end
