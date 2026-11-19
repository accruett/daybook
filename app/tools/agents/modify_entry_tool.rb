module Agents
  class ModifyEntryTool < RubyLLM::Tool
    description "Changes an entry found with list_entries, or moves it to another day. Values " \
      "and the note left out stay as they are; \"\" clears an optional value or the note. " \
      "Returns the changed entry, or an error saying which value to fix."
    parameters(
      type: "object",
      properties: {
        entry_id: { type: "integer", description: "Entry id from list_entries" },
        data: { type: "object",
          description: "Changed values keyed by the tracker's field keys" },
        note: { type: "string",
          description: "New note, at most 300 characters. Leave out to keep it." },
        logged_on: { type: "string",
          description: "New day for the entry, YYYY-MM-DD. Leave out to keep it." }
      },
      required: %w[ entry_id ]
    )

    attr_reader :entries

    def initialize(user:)
      @user = user
      @entries = []
    end

    def name
      "modify_entry"
    end

    def execute(entry_id:, data: {}, note: Entries::Update::NOT_GIVEN, logged_on: nil)
      entry = @user.entries.find_by(id: entry_id)
      if entry.nil?
        return { error: "No entry has id #{entry_id}." }
      end

      unless data.is_a?(Hash)
        return { error: "data must be an object keyed by the tracker's field keys." }
      end

      day = logged_on ? parse_day(logged_on) : Entries::Update::NOT_GIVEN
      return { error: "logged_on #{logged_on} isn't a real date." } if day.nil?

      Entries::Update.call(entry:, data:, note:, logged_on: day)

      if entry.errors.none?
        @entries << entry
        "Changed #{entry.tracker.name} for #{entry.logged_on.iso8601}: #{entry.data.to_json}"
      else
        { error: entry.errors.map { |error| "#{error.attribute} #{error.message}" }.join("; ") }
      end
    end

    private

    def parse_day(value)
      Date.iso8601(value.to_s)
    rescue Date::Error
      nil
    end
  end
end
