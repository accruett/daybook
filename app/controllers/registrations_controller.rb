class RegistrationsController < ApplicationController
  layout "auth"
  require_unauthenticated_access only: %i[ choice new create ]
  rate_limit to: 10, within: 3.minutes, only: :create,
    with: -> { render_rate_limited }

  def choice
  end

  def new
    @user = User.new
  end

  def create
    @user = Users::Register.call(registration_params)

    if @user.persisted?
      redirect_to new_session_path,
        notice: "Almost there! We've sent a confirmation link to #{@user.email_address}."
    else
      render :new, status: :unprocessable_content
    end
  end

  private
    def render_rate_limited
      @user = User.new(params.fetch(:user, {}).permit(:name, :email_address))
      flash.now[:alert] = "Try again later."
      render :new, status: :unprocessable_content
    end

    def registration_params
      params.expect(user: %i[ name email_address password password_confirmation ])
    end
end
