module Trackers
  # Switches a tracker on for a user, starting today. Switching one back on restarts it today, so
  # the days it was off don't count as missed. Returns the subscription.
  class Subscribe
    def self.call(user:, tracker:)
      new(user:, tracker:).call
    end

    def initialize(user:, tracker:)
      @user = user
      @tracker = tracker
    end

    def call
      subscription = find || create
      subscription.update!(active: true, started_on: Date.current) unless subscription.active?
      subscription
    end

    private

    def find
      @user.tracker_subscriptions.find_by(tracker: @tracker)
    end

    def create
      # A savepoint, so a lost race doesn't abort a transaction the caller has open.
      TrackerSubscription.transaction(requires_new: true) do
        @user.tracker_subscriptions.create!(tracker: @tracker, started_on: Date.current)
      end
    rescue ActiveRecord::RecordNotUnique, ActiveRecord::RecordInvalid => error
      # A concurrent request created it first; the uniqueness validation or the unique index
      # catches that, depending on timing. Use that one.
      raise if error.is_a?(ActiveRecord::RecordInvalid) &&
        !error.record.errors.of_kind?(:tracker_id, :taken)

      find || raise
    end
  end
end
