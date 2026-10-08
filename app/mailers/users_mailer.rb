class UsersMailer < ApplicationMailer
  def email_confirmation(user)
    @user = user
    @token = user.generate_token_for(:email_confirmation)
    mail subject: "Confirm your email for Daybook", to: user.email_address
  end
end
