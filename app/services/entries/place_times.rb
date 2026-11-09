module Entries
  class PlaceTimes
    def self.call(tracker:, data:, logged_on:, stored: {})
      new(tracker:, data:, logged_on:, stored:).call
    end

    def initialize(tracker:, data:, logged_on:, stored:)
      @keys = tracker.fields.select { |field| field["type"] == "datetime" }.map { _1["key"] }
      @data = data
      @logged_on = logged_on
      @stored = stored
    end

    def call
      placed = @data.dup
      later_time = nil
      @keys.reverse_each do |key|
        next unless day && placed[key].to_s.match?(EntryDataValidator::TIME_FORMAT)

        time = Time.zone.iso8601("#{day.iso8601}T#{placed[key]}")
        time -= 1.day if later_time && time >= later_time
        placed[key] = time.iso8601
        later_time = time
      end
      placed
    end

    private

    def day
      last_stored = @stored[@keys.last]
      last_stored ? Time.zone.iso8601(last_stored).to_date : @logged_on
    end
  end
end
