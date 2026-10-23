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

  def account_deleted_for_support(user_id, deleted_at)
    @user_id = user_id
    @deleted_at = deleted_at
    mail subject: "[Daybook] Account #{user_id} deleted", to: SUPPORT
  end

  def sign_up_limit_reached_for_support(ip, at)
    @ip = ip
    @at = at
    mail subject: "[Daybook] Sign-up limit reached for #{ip}", to: SUPPORT
  end
end
