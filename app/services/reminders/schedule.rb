module Reminders
  class Schedule
    def self.call(user:)
      new(user:).call
    end

    def initialize(user:)
      @user = user
    end

    def call
      reminders.group_by { |reminder| reminder[:hour] }.sort_by(&:first).map do |hour, group|
        { time: Time.zone.local(2000, 1, 1, hour).strftime("%-l%P"), reminders: group }
      end
    end

    private

    def reminders
      @user.tracker_subscriptions.active.in_catalogue_order.flat_map do |subscription|
        subscription.tracker.reminders.map do |reminder|
          { hour: reminder["hour"], tracker: subscription.tracker, text: reminder["text"],
            weekday: reminder["wday"] && Date::DAYNAMES[reminder["wday"]] }
        end
      end
    end
  end
end
