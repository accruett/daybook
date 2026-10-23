class ConfirmationsController < ApplicationController
  SENT_NOTICE = "Confirmation instructions sent (if an unconfirmed account uses that email)."

  layout "auth"
  allow_unauthenticated_access
  rate_limit to: 10, within: 3.minutes, only: :create,
    with: -> { redirect_to new_confirmation_path, alert: "Try again later." }
  rate_limit to: 3, within: 1.hour, only: :create, name: "per_email",
    by: -> { User.normalize_value_for(:email_address, params[:email_address].to_s) },
    with: -> { redirect_to new_session_path, notice: SENT_NOTICE }

  def new
  end

  def create
    Users::ResendEmailConfirmation.call(params[:email_address])

    redirect_to new_session_path, notice: SENT_NOTICE
  end

  def show
    if Users::ConfirmEmail.call(params[:token])
      redirect_to new_session_path, notice: "Your email is confirmed. You can sign in now."
    else
      redirect_to new_confirmation_path,
        alert: "Confirmation link is invalid or has expired. Request a new one below."
    end
  end
end
