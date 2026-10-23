class NoEmailRegistrationsController < ApplicationController
  layout "auth"
  require_unauthenticated_access only: %i[ new create ]
  rate_limit to: 5, within: 1.day, only: :create,
    with: -> { render_refused "Try again tomorrow." }
  include SignUpProtection
  before_action :require_generated_username, only: :create

  def new
    session[:no_email_username] = Users::GenerateUsername.call
    @user = User.new(username: session[:no_email_username])
  end

  def create
    user_params = params.expect(user: %i[ password password_confirmation no_email_warning ])
    @user = Users::RegisterWithoutEmail.call(username: session[:no_email_username],
      password: user_params[:password], password_confirmation: user_params[:password_confirmation],
      no_email_warning: user_params[:no_email_warning])

    if @user.persisted?
      count_sign_up
      session.delete(:no_email_username)
      start_new_session_for @user
      redirect_to no_email_recovery_codes_path
    else
      render :new, status: :unprocessable_content
    end
  end

  private
    def require_generated_username
      redirect_to new_no_email_registration_path if session[:no_email_username].nil?
    end

    def render_refused(alert)
      @user = User.new(username: session[:no_email_username])
      flash.now[:alert] = alert
      render :new, status: :unprocessable_content
    end
end
