class ConfirmationsController < ApplicationController
  layout "auth"
  allow_unauthenticated_access
  rate_limit to: 10, within: 3.minutes, only: :create,
    with: -> { redirect_to new_confirmation_path, alert: "Try again later." }

  def new
  end

  def create
    Users::ResendEmailConfirmation.call(params[:email_address])

    redirect_to new_session_path,
      notice: "Confirmation instructions sent (if an unconfirmed account uses that email)."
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
