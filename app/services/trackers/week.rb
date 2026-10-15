module Trackers
  class Week
    def self.call(user:, week_of: Date.current)
      new(user:, week_of:).call
    end

    def initialize(user:, week_of:)
      @user = user
      @today = Date.current
      @days = [ week_of, @today ].min.all_week.to_a
    end

    def call
      subscriptions = @user.tracker_subscriptions.active
        .eager_load(:tracker).merge(Tracker.habit.ordered).to_a
      entries = Entry.includes(:tracker)
        .where(tracker_subscription: subscriptions, logged_on: @days)
        .order(logged_on: :desc, created_at: :desc, id: :desc).to_a
      entries_by_subscription = entries.group_by(&:tracker_subscription_id)
      first_start = subscriptions.map(&:started_on).min
      current = @days.include?(@today)

      {
        days: @days,
        today: @today,
        current:,
        previous_week: (@days.first - 1.week if first_start && first_start < @days.first),
        next_week: (@days.first + 1.week unless current),
        trackers: subscriptions.map do |subscription|
          tracker(subscription, entries_by_subscription.fetch(subscription.id, []))
        end,
        entries: entries.group_by(&:logged_on)
      }
    end

    private

    def tracker(subscription, entries)
      logged_dates = entries.to_set(&:logged_on)

      cells = @days.map do |date|
        loggable = subscription.loggable_on?(date)
        { date:, state: state(date, loggable, logged_dates), loggable: }
      end

      {
        tracker: subscription.tracker,
        days: cells,
        logged: cells.count { |cell| cell[:state] == :logged },
        counted: cells.count { |cell| cell[:state].in?(%i[ logged missed today ]) }
      }
    end

    def state(date, loggable, logged_dates)
      if date > @today
        :future
      elsif logged_dates.include?(date)
        :logged
      elsif !loggable
        :before_start
      elsif date == @today
        :today
      else
        :missed
      end
    end
  end
end
