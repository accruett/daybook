module Reminders
  class Send
    INACTIVE_AFTER = 14.days

    def self.call
      new.call
    end

    def call
      recipients.find_each do |user|
        reminders = Due.call(user:)
        RemindersMailer.due(user, reminders).deliver_later if reminders.any?
      end
    end

    private

    def recipients
      User.with_email.where(reminders_on: true, last_active_at: INACTIVE_AFTER.ago..)
    end
  end
end
