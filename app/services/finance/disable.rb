module Finance
  class Disable
    def self.call(user:)
      new(user:).call
    end

    def initialize(user:)
      @user = user
    end

    def call
      TrackerSubscription.transaction do
        Tracker.built_in.finance.ordered.map do |tracker|
          Trackers::Unsubscribe.call(user: @user, tracker:)
        end
      end
    end
  end
end
