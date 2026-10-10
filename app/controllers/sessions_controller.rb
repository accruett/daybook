class SessionsController < ApplicationController
  layout "auth"
  require_unauthenticated_access only: %i[ new create ]
  rate_limit to: 10, within: 3.minutes, only: :create,
    with: -> { redirect_to new_session_path, alert: "Try again later." }

  def new
  end

  def create
    if (user = User.authenticate_by(params.permit(:email_address, :password))).nil?
      flash.now[:alert] = "Try another email address or password."
      render :new, status: :unprocessable_entity
    elsif !user.email_confirmed?
      @unconfirmed = true
      flash.now[:alert] = "Please confirm your email address before signing in."
      render :new, status: :unprocessable_entity
    else
      start_new_session_for user
      redirect_to after_authentication_url
    end
  end

  def destroy
    terminate_session
    redirect_to new_session_path, status: :see_other, notice: "You've signed out."
  end
end
