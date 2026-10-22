class ApplicationMailer < ActionMailer::Base
  SUPPORT = "support@accruett.com"

  default from: "Daybook by Accruett <no-reply@accruett.com>"
  layout "mailer"
end
