module Mcp
  class ListTrackersTool < MCP::Tool
    tool_name "list_trackers"
    title "List trackers"
    description <<~TEXT
      Lists the trackers the user has switched on in Daybook: habits (Deep work, Sleep, Workout…)
      and finance (Income, Expense, Investment). Each tracker has fields that an entry records.
      Field values by type: duration is whole minutes, time is "HH:MM", datetime is ISO 8601 with
      a UTC offset, number is a number, money is an amount in Indian rupees above 0 with at most
      2 decimals, text is at most 500 characters, choice is exactly one of the field's options.
      Use a tracker's key and field keys with log_entry and list_entries.
    TEXT
    input_schema(properties: {})
    annotations(read_only_hint: true, destructive_hint: false, idempotent_hint: true,
      open_world_hint: false)

    def self.call(server_context:)
      subscriptions = server_context[:user].tracker_subscriptions.active
        .eager_load(:tracker).merge(Tracker.ordered)
      trackers = subscriptions.map do |subscription|
        tracker = subscription.tracker
        { key: tracker.key, name: tracker.name, description: tracker.description,
          section: tracker.section, fields: tracker.fields }
      end

      MCP::Tool::Response.new([ { type: "text", text: { trackers: }.to_json } ],
        structured_content: { trackers: })
    end
  end
end
