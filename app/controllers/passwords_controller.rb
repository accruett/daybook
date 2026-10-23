class PasswordsController < ApplicationController
  SENT_NOTICE = "Password reset instructions sent (if user with that email address exists)."

  layout "auth"
  allow_unauthenticated_access
  before_action :set_user_by_token, only: %i[ edit update ]
  rate_limit to: 10, within: 3.minutes, only: :create,
    with: -> { redirect_to new_password_path, alert: "Try again later." }
  rate_limit to: 3, within: 1.hour, only: :create, name: "per_email",
    by: -> { User.normalize_value_for(:email_address, params[:email_address].to_s) },
    with: -> { redirect_to new_session_path, notice: SENT_NOTICE }

  def new
  end

  def create
    if user = User.find_by(email_address: params[:email_address])
      PasswordsMailer.reset(user).deliver_later
    end

    redirect_to new_session_path, notice: SENT_NOTICE
  end

  def edit
  end

  def update
    Accounts::ResetPassword.call(user: @user, password: params[:password],
      password_confirmation: params[:password_confirmation])

    if @user.errors.none?
      redirect_to new_session_path, notice: "Password has been reset."
    else
      render :edit, status: :unprocessable_content
    end
  end

  private
    def set_user_by_token
      @user = User.find_by_password_reset_token!(params[:token])
    rescue ActiveSupport::MessageVerifier::InvalidSignature
      redirect_to new_password_path, alert: "Password reset link is invalid or has expired."
    end
end
