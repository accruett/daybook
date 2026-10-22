module Settings
  class AccountsController < ApplicationController
    DELETE_ATTEMPTS = 3

    before_action :set_user

    def show
      render locals: { user: @user }
    end

    def update
      Accounts::Update.call(user: @user, name: params.expect(user: :name)[:name])

      if @user.errors.none?
        redirect_to settings_account_path, notice: "Your name is saved."
      else
        render :show, locals: { user: @user }, status: :unprocessable_content
      end
    end

    def destroy
      attempts = cache_store.increment("account-delete:#{@user.id}", 1, expires_in: 1.hour).to_i

      if attempts > DELETE_ATTEMPTS
        redirect_to settings_account_path, alert: "Too many attempts to delete your account. " \
          "Try again in an hour."
      elsif Accounts::Destroy.call(user: @user, password: params[:current_password]).destroyed?
        cookies.delete(:session_id)
        redirect_to root_path, status: :see_other, notice: "Your Daybook account is deleted."
      else
        render :show, locals: { user: @user, delete_attempts_left: DELETE_ATTEMPTS - attempts },
          status: :unprocessable_content
      end
    end

    private
      def set_user
        @user = User.find(Current.user.id)
      end
  end
end
