module Mcp
  class DeleteEntryTool < MCP::Tool
    tool_name "delete_entry"
    title "Delete an entry"
    description <<~TEXT
      Deletes an entry the user already logged. Call list_entries first for its id. Delete only
      an entry the user asked to delete; if you can't tell which one they mean, ask them first.
      Deleting can't be undone, so tell the user what was deleted.
    TEXT
    input_schema(
      properties: {
        entry_id: { type: "integer", description: "Entry id from list_entries" }
      },
      required: [ "entry_id" ]
    )
    annotations(
      read_only_hint: false,
      destructive_hint: true,
      idempotent_hint: true,
      open_world_hint: false
    )

    def self.call(entry_id:, server_context:)
      entry = server_context[:user].entries.find_by(id: entry_id)
      if entry.nil?
        return error("No entry has id #{entry_id}. Call list_entries for ids.")
      end

      entry.destroy
      success(entry)
    end

    def self.success(entry)
      result = {
        deleted: {
          id: entry.id,
          tracker: entry.tracker.name,
          logged_on: entry.logged_on.iso8601,
          data: entry.data,
          note: entry.note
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
