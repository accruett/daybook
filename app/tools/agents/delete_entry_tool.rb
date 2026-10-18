module Agents
  class DeleteEntryTool < RubyLLM::Tool
    description "Deletes an entry found with list_entries. Returns what was deleted."
    parameters(
      type: "object",
      properties: {
        entry_id: { type: "integer", description: "Entry id from list_entries" }
      },
      required: %w[ entry_id ]
    )

    attr_reader :entries

    def initialize(user:)
      @user = user
      @entries = []
    end

    def name
      "delete_entry"
    end

    def execute(entry_id:)
      entry = @user.entries.find_by(id: entry_id)
      if entry.nil?
        return { error: "No entry has id #{entry_id}." }
      end

      entry.destroy
      @entries << entry
      "Deleted #{entry.tracker.name} for #{entry.logged_on.iso8601}: " \
        "#{entry.slice(:data, :note).to_json}"
    end
  end
end
