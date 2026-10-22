module Mcp
  class ListEntriesTool < MCP::Tool
    tool_name "list_entries"
    title "List entries"
    description <<~TEXT
      Lists the entries the user logged in Daybook between two days, newest first, at most 14 days
      at a time. Use it to find an entry the user refers to ("yesterday's workout") or to answer
      questions about what they logged. Each entry has its id, tracker key and name, the day it
      counts for, its data keyed by the tracker's field keys (see list_trackers) and its note.
      Pass an entry's id to modify_entry to change it, or to delete_entry to delete it.
    TEXT
    input_schema(
      properties: {
        from: { type: "string", pattern: "^\\d{4}-\\d{2}-\\d{2}$",
          description: "First day, YYYY-MM-DD. Defaults to 6 days before `to`." },
        to: { type: "string", pattern: "^\\d{4}-\\d{2}-\\d{2}$",
          description: "Last day, YYYY-MM-DD. Defaults to today." },
        tracker_key: { type: "string", description: "Only this tracker's entries" }
      }
    )
    annotations(read_only_hint: true, destructive_hint: false, idempotent_hint: true,
      open_world_hint: false)

    def self.call(server_context:, from: nil, to: nil, tracker_key: nil)
      last_day = to ? Date.iso8601(to) : Date.current
      first_day = from ? Date.iso8601(from) : last_day - 6
      if first_day > last_day
        return error("from #{first_day.iso8601} is after to #{last_day.iso8601}.")
      end
      if last_day - first_day >= 14
        return error("Ask for 14 days or fewer at a time.")
      end

      entries = server_context[:user].entries.eager_load(:tracker)
        .where(logged_on: first_day..last_day)
        .order(logged_on: :desc, created_at: :desc, id: :desc)
      entries = entries.where(trackers: { key: tracker_key }) if tracker_key

      result = {
        from: first_day.iso8601,
        to: last_day.iso8601,
        entries: entries.map do |entry|
          { id: entry.id, tracker_key: entry.tracker.key, tracker: entry.tracker.name,
            logged_on: entry.logged_on.iso8601, data: entry.data, note: entry.note }
        end
      }

      MCP::Tool::Response.new([ { type: "text", text: result.to_json } ],
        structured_content: result)
    rescue Date::Error
      error("from and to must be real dates.")
    end

    def self.error(message)
      MCP::Tool::Response.new([ { type: "text", text: message } ], error: true)
    end
    private_class_method :error
  end
end
