module Entries
  class Create
    def self.call(subscription:, logged_on:, data:, source:, note: nil)
      new(subscription:, logged_on:, data:, source:, note:).call
    end

    def initialize(subscription:, logged_on:, data:, source:, note:)
      @subscription = subscription
      @logged_on = logged_on
      @data = data
      @source = source
      @note = note
    end

    def call
      @subscription.entries.create(
        logged_on: @logged_on,
        data: CastData.call(tracker: @subscription.tracker, raw: @data),
        source: @source,
        note: @note
      )
    end
  end
end
