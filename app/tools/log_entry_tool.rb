class LogEntryTool < MCP::Tool
  tool_name "log_entry"
  title "Log an entry"
  description <<~TEXT
    Adds an entry to one of the user's switched-on trackers. Call list_trackers first for the
    tracker ids and their fields. `data` holds a value under each field key, in the format its
    field type needs; leave out optional fields that weren't mentioned. Habits can be logged
    for today or earlier days since the tracker was switched on, finance for today or any
    earlier day. If it fails, the error says which value to fix.
  TEXT
  input_schema(
    properties: {
      tracker_id: { type: "integer", description: "Tracker id from list_trackers" },
      data: { type: "object", description: "Values keyed by the tracker's field keys" },
      logged_on: { type: "string", pattern: "^\\d{4}-\\d{2}-\\d{2}$",
        description: "Day the entry counts for, YYYY-MM-DD. Defaults to today." },
      note: { type: "string", description: "Optional note, at most 1000 characters" }
    },
    required: [ "tracker_id", "data" ]
  )
  annotations(read_only_hint: false, destructive_hint: false, idempotent_hint: false,
    open_world_hint: false)

  def self.call(tracker_id:, data:, server_context:, logged_on: nil, note: nil)
    subscription = server_context[:user].tracker_subscriptions.active.find_by(tracker_id:)
    if subscription.nil?
      return error("No switched-on tracker has id #{tracker_id}. Call list_trackers for the ids.")
    end

    date = logged_on ? Date.iso8601(logged_on) : Date.current
    entry = Entries::Create.call(subscription:, logged_on: date, data:, note:)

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

    MCP::Tool::Response.new([ { type: "text", text: result.to_json } ], structured_content: result)
  end
  private_class_method :success

  def self.error(message)
    MCP::Tool::Response.new([ { type: "text", text: message } ], error: true)
  end
  private_class_method :error
end
