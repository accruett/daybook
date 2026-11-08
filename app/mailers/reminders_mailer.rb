class RemindersMailer < ApplicationMailer
  helper_method :section_url

  def due(user, reminders)
    @user = user
    @reminders = reminders
    @unsubscribe_url = unsubscribe_settings_notifications_url(
      token: user.generate_token_for(:reminders_unsubscribe)
    )
    headers "List-Unsubscribe" => "<#{@unsubscribe_url}>",
      "List-Unsubscribe-Post" => "List-Unsubscribe=One-Click"

    names = reminders.map { |reminder| reminder[:name] }.uniq.join(", ")
    mail subject: "Time to log: #{names}", to: user.email_address
  end

  private

  def section_url(section)
    if section == "finance"
      finance_url
    else
      root_url
    end
  end
end
