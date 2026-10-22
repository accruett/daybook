class RecoveriesController < ApplicationController
  layout "auth"
  allow_unauthenticated_access
  rate_limit to: 10, within: 3.minutes, only: :create,
    with: -> { redirect_to new_recovery_path, alert: "Try again later." }
  rate_limit to: 5, within: 1.hour, only: :create, name: "per_username",
    by: -> { User.normalize_value_for(:username, params[:username].to_s) },
    with: -> { redirect_to new_recovery_path, alert: "Try again later." }

  def new
  end

  def create
    @user = Accounts::Recover.call(username: params[:username], code: params[:code],
      password: params[:password], password_confirmation: params[:password_confirmation])

    if @user.errors.none?
      redirect_to new_session_path, notice: "Password reset. You have " \
        "#{helpers.pluralize(@user.recovery_codes.unused.count, "recovery code")} left."
    else
      render :new, status: :unprocessable_content
    end
  end
end
