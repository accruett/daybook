module NoEmailRegistrations
  class RecoveryCodesController < ApplicationController
    layout "auth"
    skip_before_action :require_saved_recovery_codes
    before_action :set_user

    def show
      @codes = recovery_codes
    end

    def update
      Accounts::ConfirmRecoveryCodes.call(user: @user, code: params[:code])

      if @user.errors.none?
        session.delete(:recovery_codes)
        redirect_to root_path, notice: "Your account is ready."
      else
        @codes = recovery_codes
        render :show, status: :unprocessable_content
      end
    end

    private
      def set_user
        @user = User.no_email.find(Current.user.id)
        redirect_to root_path if @user.recovery_codes_saved_at?
      end

      def recovery_codes
        codes = session[:recovery_codes].to_a

        if @user.recovery_codes.exists?(code_digest: RecoveryCode.digest(codes.first))
          codes
        else
          session[:recovery_codes] = Accounts::GenerateRecoveryCodes.call(@user)
        end
      end
  end
end
