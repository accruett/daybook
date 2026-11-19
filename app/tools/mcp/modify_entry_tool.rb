module Mcp
  class ModifyEntryTool < MCP::Tool
    tool_name "modify_entry"
    title "Change an entry"
    description <<~TEXT
      Changes an entry the user already logged. Call list_entries first for its id. Send only
      what the user asked to change: values in `data` under their field keys, in the format the
      field type needs (see list_trackers), and `note` only if they asked to change it. Values
      and the note left out stay as they are. Send "" to clear an optional value or the note,
      only when the user asked to clear it. Send `logged_on` only to move the entry to another
      day; datetime values not sent move with it. The tracker can't change. If it fails, the
      error says which value to fix.
    TEXT
    input_schema(
      properties: {
        entry_id: { type: "integer", description: "Entry id from list_entries" },
        data: { type: "object", description: "Changed values keyed by the tracker's field keys" },
        note: { type: "string", description: "New note, at most 300 characters" },
        logged_on: { type: "string", pattern: "^\\d{4}-\\d{2}-\\d{2}$",
          description: "New day the entry counts for, YYYY-MM-DD" }
      },
      required: [ "entry_id" ]
    )
    annotations(read_only_hint: false, destructive_hint: true, idempotent_hint: true,
      open_world_hint: false)

    def self.call(entry_id:, server_context:, data: {}, note: Entries::Update::NOT_GIVEN,
      logged_on: nil)
      entry = server_context[:user].entries.find_by(id: entry_id)
      if entry.nil?
        return error("No entry has id #{entry_id}. Call list_entries for ids.")
      end

      day = logged_on ? parse_day(logged_on) : Entries::Update::NOT_GIVEN
      return error("logged_on #{logged_on} isn't a real date.") if day.nil?

      Entries::Update.call(entry:, data:, note:, logged_on: day)

      if entry.errors.none?
        success(entry)
      else
        error(entry.errors.map { |error| "#{error.attribute} #{error.message}" }.join("; "))
      end
    end

    def self.parse_day(value)
      Date.iso8601(value.to_s)
    rescue Date::Error
      nil
    end
    private_class_method :parse_day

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
