require "net/smtp"

class MailDeliveryJob < ActionMailer::MailDeliveryJob
  retry_on Net::OpenTimeout, Net::ReadTimeout, Net::SMTPServerBusy, Errno::ECONNREFUSED,
    wait: :polynomially_longer, attempts: 5
end
