module Entries
  class Update
    NOT_GIVEN = Object.new.freeze

    def self.call(entry:, data:, note: NOT_GIVEN, logged_on: NOT_GIVEN)
      new(entry:, data:, note:, logged_on:).call
    end

    def initialize(entry:, data:, note:, logged_on:)
      @entry = entry
      @data = data.to_h.deep_stringify_keys
      @note = note
      @logged_on = logged_on
    end

    def call
      cast = CastData.call(tracker: @entry.tracker, raw: @data)
      attributes = { data: @entry.data.except(*@data.keys).merge(cast) }
      attributes[:note] = @note unless @note.equal?(NOT_GIVEN)
      unless @logged_on.equal?(NOT_GIVEN)
        attributes[:logged_on] = @logged_on
        attributes[:data] = move_unsent_times(attributes[:data])
      end
      @entry.update(attributes)
      @entry
    end

    private

    def move_unsent_times(data)
      return data if @logged_on.nil?

      days = (@logged_on - @entry.logged_on).to_i
      keys = @entry.tracker.fields.select { |field| field["type"] == "datetime" }.map { _1["key"] }
      (keys - @data.keys).each_with_object(data.dup) do |key, moved|
        next if moved[key].nil?

        moved[key] = (Time.zone.iso8601(moved[key]) + days.days).iso8601
      end
    end
  end
end
