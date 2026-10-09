module Entries
  class Update
    NOT_GIVEN = Object.new.freeze

    def self.call(entry:, data:, note: NOT_GIVEN)
      new(entry:, data:, note:).call
    end

    def initialize(entry:, data:, note:)
      @entry = entry
      @data = data.to_h.deep_stringify_keys
      @note = note
    end

    def call
      cast = CastData.call(tracker: @entry.tracker, raw: @data)
      attributes = { data: @entry.data.except(*@data.keys).merge(cast) }
      attributes[:note] = @note unless @note.equal?(NOT_GIVEN)
      @entry.update(attributes)
      @entry
    end
  end
end
