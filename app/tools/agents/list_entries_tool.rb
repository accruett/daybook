module Agents
  class ListEntriesTool < RubyLLM::Tool
    description "Lists the user's entries between two days, newest first, at most 14 days at a " \
      "time, each with its tracker key, day, data and note."
    parameters(
      type: "object",
      properties: {
        from: { type: "string", description: "First day, YYYY-MM-DD. Leave out for 6 days " \
          "before `to`." },
        to: { type: "string", description: "Last day, YYYY-MM-DD. Leave out for today." },
        tracker_key: { type: "string", description: "Only this tracker's entries" }
      }
    )

    def initialize(user:)
      @user = user
    end

    def name
      "list_entries"
    end

    def execute(from: nil, to: nil, tracker_key: nil)
      last_day = to ? Date.iso8601(to) : Date.current
      first_day = from ? Date.iso8601(from) : last_day - 6
      if first_day > last_day
        return { error: "from #{first_day.iso8601} is after to #{last_day.iso8601}." }
      end
      if last_day - first_day >= 14
        return { error: "Ask for 14 days or fewer at a time." }
      end

      entries = @user.entries.eager_load(:tracker).where(logged_on: first_day..last_day)
        .order(logged_on: :desc, created_at: :desc, id: :desc)
      entries = entries.where(trackers: { key: tracker_key }) if tracker_key

      {
        from: first_day.iso8601,
        to: last_day.iso8601,
        entries: entries.map do |entry|
          { id: entry.id, tracker_key: entry.tracker.key, tracker: entry.tracker.name,
            logged_on: entry.logged_on.iso8601, data: entry.data, note: entry.note }
        end
      }
    rescue Date::Error
      { error: "from and to must be real dates." }
    end
  end
end
