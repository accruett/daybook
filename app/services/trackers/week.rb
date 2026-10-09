module Trackers
  # Read model for the Today page: the user's active habit trackers and, for one Monday–Sunday
  # week, the state of each day. Weeks after the current one are clamped to the current week.
  #
  # Day states: :logged, :missed, :today (not logged yet), :future, and :before_start (before the
  # tracker was switched on, so it doesn't count as missed).
  class Week
    Cell = Data.define(:date, :state, :loggable)
    Row = Data.define(:tracker, :cells, :today_entries) do
      def logged_count = cells.count { |cell| cell.state == :logged }
      def counted_days = cells.count { |cell| cell.state.in?(%i[ logged missed today ]) }
    end

    attr_reader :days, :rows

    def self.call(user:, week_of: Date.current)
      new(user:, week_of:)
    end

    def initialize(user:, week_of:)
      @today = Date.current
      @days = [ week_of, @today ].min.all_week.to_a
      @subscriptions = user.tracker_subscriptions.active
        .eager_load(:tracker).merge(Tracker.habit.ordered).to_a
      @entries = load_entries
      @rows = @subscriptions.map { |subscription| build_row(subscription) }
    end

    def starts_on = days.first
    def ends_on = days.last
    def current? = days.include?(@today)
    def today?(date) = date == @today
    def empty? = rows.empty?

    def previous_week
      first_start = @subscriptions.map(&:started_on).min
      starts_on - 1.week if first_start && first_start < starts_on
    end

    def next_week
      starts_on + 1.week unless current?
    end

    private

    def load_entries
      Entry.where(tracker_subscription: @subscriptions, logged_on: days | [ @today ])
        .chronological.group_by(&:tracker_subscription_id)
    end

    def build_row(subscription)
      entries = @entries.fetch(subscription.id, [])
      logged_dates = entries.to_set(&:logged_on)
      cells = days.map do |date|
        loggable = subscription.loggable_on?(date)
        Cell.new(date:, state: state_for(date, loggable, logged_dates), loggable:)
      end
      Row.new(tracker: subscription.tracker, cells:,
        today_entries: entries.select { |entry| entry.logged_on == @today })
    end

    def state_for(date, loggable, logged_dates)
      if date > @today then :future
      elsif logged_dates.include?(date) then :logged
      elsif !loggable then :before_start
      elsif date == @today then :today
      else :missed
      end
    end
  end
end
