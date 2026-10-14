class OauthMailer < ApplicationMailer
  def connection_expiring(user, application)
    @user = user
    @application = application
    mail subject: "Your #{application.name} connection to Daybook expires tomorrow",
      to: user.email_address
  end
end
