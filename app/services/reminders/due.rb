module Reminders
  class Due
    def self.call(user:)
      new(user:).call
    end

    def initialize(user:)
      @user = user
      @now = Time.current
    end

    def call
      @user.tracker_subscriptions.active.in_catalogue_order.flat_map do |subscription|
        tracker = subscription.tracker

        tracker.reminders
          .select { |reminder| scheduled_now?(reminder) && !logged?(subscription, reminder) }
          .map do |reminder|
            { name: tracker.name, text: reminder["text"], section: tracker.section }
          end
      end
    end

    private

    def scheduled_now?(reminder)
      reminder["hour"] == @now.hour && reminder.fetch("wday", @now.wday) == @now.wday
    end

    def logged?(subscription, reminder)
      subscription.entries
        .where(logged_on: days_covered(reminder))
        .where("data @> ?", reminder.fetch("logged_with", {}).to_json)
        .exists?
    end

    def days_covered(reminder)
      if reminder["wday"]
        (@now.to_date - 6)..@now.to_date
      else
        @now.to_date
      end
    end
  end
end
