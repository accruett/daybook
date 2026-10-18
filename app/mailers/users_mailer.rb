class UsersMailer < ApplicationMailer
  def email_confirmation(user)
    @user = user
    @token = user.generate_token_for(:email_confirmation)
    mail subject: "Confirm your email for Daybook", to: user.email_address
  end

  def account_deleted(name, email_address)
    @name = name
    mail subject: "Your Daybook account was deleted", to: email_address
  end
end
