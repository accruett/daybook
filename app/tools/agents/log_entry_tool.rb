module Agents
  class LogEntryTool < RubyLLM::Tool
    description "Adds an entry to one of the user's trackers listed in the instructions. " \
      "Returns what was logged, or an error saying which value to fix."
    parameters(
      type: "object",
      properties: {
        tracker_key: { type: "string", description: "Tracker key from the instructions" },
        data: { type: "object", description: "Values keyed by the tracker's field keys" },
        logged_on: { type: "string",
          description: "Day the entry counts for, YYYY-MM-DD. Leave out for today." },
        note: { type: "string",
          description: "What the user said about this entry that no field holds, in their " \
            "own words. At most 300 characters." }
      },
      required: %w[ tracker_key data ]
    )

    attr_reader :entries

    def initialize(user:, agent_request:)
      @user = user
      @agent_request = agent_request
      @entries = []
    end

    def name
      "log_entry"
    end

    def execute(tracker_key:, data:, logged_on: nil, note: nil)
      subscription = @user.tracker_subscriptions.active.joins(:tracker)
        .find_by(trackers: { key: tracker_key })
      if subscription.nil?
        return { error: "No tracker has key #{tracker_key}." }
      end

      unless data.is_a?(Hash)
        return { error: "data must be an object keyed by the tracker's field keys." }
      end

      date = logged_on ? Date.iso8601(logged_on) : Date.current
      entry = Entries::Create.call(
        subscription:,
        logged_on: date,
        data:,
        source: "agent",
        source_id: @agent_request.id,
        note:
      )

      if entry.persisted?
        @entries << entry
        "Logged #{entry.tracker.name} for #{entry.logged_on.iso8601}: #{entry.data.to_json}. " \
          "If the message mentions something else that's missing a required value, call " \
          "ask_user before replying."
      else
        { error: entry.errors.map { |error| "#{error.attribute} #{error.message}" }.join("; ") }
      end
    rescue Date::Error
      { error: "logged_on #{logged_on} isn't a real date." }
    end
  end
end
