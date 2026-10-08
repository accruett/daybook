class RegistrationsController < ApplicationController
  layout "auth"
  require_unauthenticated_access only: %i[ new create ]
  rate_limit to: 10, within: 3.minutes, only: :create,
    with: -> { render_rate_limited }

  def new
    @user = User.new
  end

  def create
    @user = Users::Register.call(registration_params)

    if @user.persisted?
      start_new_session_for @user
      redirect_to after_authentication_url, notice: "Welcome to Daybook, #{@user.name}!"
    else
      render :new, status: :unprocessable_entity
    end
  end

  private
    def render_rate_limited
      @user = User.new(params.fetch(:user, {}).permit(:name, :email_address))
      flash.now[:alert] = "Try again later."
      render :new, status: :unprocessable_entity
    end

    def registration_params
      params.expect(user: %i[ name email_address password password_confirmation ])
    end
end
