module Trackers
  # Switches a tracker off for a user. The subscription is kept (inactive), never deleted.
  # Returns the subscription, or nil when the user never switched it on.
  class Unsubscribe
    def self.call(user:, tracker:)
      new(user:, tracker:).call
    end

    def initialize(user:, tracker:)
      @user = user
      @tracker = tracker
    end

    def call
      subscription = @user.tracker_subscriptions.find_by(tracker: @tracker)
      subscription&.update!(active: false)
      subscription
    end
  end
end
