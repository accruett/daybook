module Mcp
  class LogEntryTool < MCP::Tool
    tool_name "log_entry"
    title "Log an entry"
    description <<~TEXT
      Adds an entry to one of the user's switched-on trackers. Call list_trackers first for the
      tracker keys and their fields. `data` holds a value under each field key, in the format its
      field type needs; leave out optional fields that weren't mentioned, unless the tracker's
      description says an AI can estimate them: then estimate them. Pick a choice option
      when what the user said clearly matches it (ran → Run). Fill a text field only with what
      the user said, never a guess. Put in the note only what the user said that no field holds,
      copied word for word, never their whole message. If a required value is missing,
      ask the user for it instead of guessing. Habits can be logged
      for today or earlier days since the tracker was switched on, finance for today or any
      earlier day. If it fails, the error says which value to fix.
    TEXT
    input_schema(
      properties: {
        tracker_key: { type: "string", description: "Tracker key from list_trackers" },
        data: { type: "object", description: "Values keyed by the tracker's field keys" },
        logged_on: { type: "string", pattern: "^\\d{4}-\\d{2}-\\d{2}$",
          description: "Day the entry counts for, YYYY-MM-DD. Defaults to today." },
        note: { type: "string", description: "Optional note, at most 300 characters" }
      },
      required: [ "tracker_key", "data" ]
    )
    annotations(read_only_hint: false, destructive_hint: false, idempotent_hint: false,
      open_world_hint: false)

    def self.call(tracker_key:, data:, server_context:, logged_on: nil, note: nil)
      subscription = server_context[:user].tracker_subscriptions.active.joins(:tracker)
        .find_by(trackers: { key: tracker_key })
      if subscription.nil?
        return error("No switched-on tracker has key #{tracker_key}. Call list_trackers for keys.")
      end

      date = logged_on ? Date.iso8601(logged_on) : Date.current
      entry = Entries::Create.call(subscription:, logged_on: date, data:, source: "mcp", note:)

      if entry.persisted?
        success(entry)
      else
        error(entry.errors.map { |error| "#{error.attribute} #{error.message}" }.join("; "))
      end
    rescue Date::Error
      error("logged_on #{logged_on} isn't a real date.")
    end

    def self.success(entry)
      result = {
        entry: {
          id: entry.id,
          tracker: entry.tracker.name,
          logged_on: entry.logged_on.iso8601, data: entry.data, note: entry.note
        }
      }

      MCP::Tool::Response.new([ { type: "text", text: result.to_json } ],
        structured_content: result)
    end
    private_class_method :success

    def self.error(message)
      MCP::Tool::Response.new([ { type: "text", text: message } ], error: true)
    end
    private_class_method :error
  end
end
