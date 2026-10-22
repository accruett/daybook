class SessionsController < ApplicationController
  layout "auth"
  require_unauthenticated_access only: %i[ new create ]
  skip_before_action :require_saved_recovery_codes, only: :destroy
  rate_limit to: 10, within: 3.minutes, only: :create,
    with: -> { redirect_to new_session_path, alert: "Try again later." }
  rate_limit to: 10, within: 15.minutes, only: :create, name: "per_login",
    by: -> { User.normalize_value_for(:username, params[:login].to_s) },
    with: -> { redirect_to new_session_path, alert: "Try again later." }

  def new
  end

  def create
    if (user = authenticate).nil?
      flash.now[:alert] = "Try another email, username or password."
      render :new, status: :unprocessable_content
    elsif user.email_address && !user.email_confirmed?
      @unconfirmed = true
      flash.now[:alert] = "Please confirm your email address before signing in."
      render :new, status: :unprocessable_content
    else
      start_new_session_for user
      redirect_to after_authentication_url
    end
  end

  def destroy
    terminate_session
    redirect_to new_session_path, status: :see_other, notice: "You've signed out."
  end

  private
    def authenticate
      User.authenticate_by(email_address: params[:login], password: params[:password]) ||
        User.authenticate_by(username: params[:login], password: params[:password])
    end
end
