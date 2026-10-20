module Entries
  class Create
    def self.call(subscription:, logged_on:, data:, source:, source_id: nil, note: nil)
      new(subscription:, logged_on:, data:, source:, source_id:, note:).call
    end

    def initialize(subscription:, logged_on:, data:, source:, source_id:, note:)
      @subscription = subscription
      @logged_on = logged_on
      @data = data
      @source = source
      @source_id = source_id
      @note = note
    end

    def call
      @subscription.entries.create(
        logged_on: @logged_on,
        data: CastData.call(tracker: @subscription.tracker, raw: @data),
        source: @source,
        source_id: @source_id,
        note: @note
      )
    end
  end
end
