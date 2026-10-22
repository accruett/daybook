module Settings
  module Account
    class PasswordsController < ApplicationController
      rate_limit to: 10, within: 3.minutes, only: :update,
        with: -> { redirect_to settings_account_path, alert: "Try again later." }

      def update
        @user = Accounts::ChangePassword.call(user: User.find(Current.user.id),
          session: Current.session, password_challenge: password_params[:password_challenge],
          password: password_params[:password],
          password_confirmation: password_params[:password_confirmation])

        if @user.errors.none?
          redirect_to settings_account_path,
            notice: "Password changed. Other devices and connected apps are signed out."
        else
          render "settings/accounts/show", locals: { user: @user }, status: :unprocessable_content
        end
      end

      private
        def password_params
          params.expect(user: %i[ password_challenge password password_confirmation ])
        end
    end
  end
end
