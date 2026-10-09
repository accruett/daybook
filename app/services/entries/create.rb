module Entries
  class Create
    def self.call(subscription:, logged_on:, data:, note: nil)
      new(subscription:, logged_on:, data:, note:).call
    end

    def initialize(subscription:, logged_on:, data:, note:)
      @subscription = subscription
      @logged_on = logged_on
      @data = data
      @note = note
    end

    def call
      @subscription.entries.create(
        logged_on: @logged_on,
        data: CastData.call(tracker: @subscription.tracker, raw: @data),
        note: @note
      )
    end
  end
end
