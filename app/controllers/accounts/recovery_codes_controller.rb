module Accounts
  class RecoveryCodesController < ApplicationController
    rate_limit to: 10, within: 3.minutes, only: :create,
      with: -> { redirect_to account_path, alert: "Try again later." }

    def create
      @user = User.no_email.find(Current.user.id)

      if @user.authenticate(params[:recovery_codes_password].to_s)
        @codes = Accounts::GenerateRecoveryCodes.call(@user)
      else
        @user.errors.add(:recovery_codes_password, "is incorrect")
        render "accounts/show", status: :unprocessable_entity
      end
    end
  end
end
