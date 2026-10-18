class DaybookAgent < RubyLLM::Agent
  inputs :user

  instructions trackers: -> {
    subscriptions = user.tracker_subscriptions.active.eager_load(:tracker).merge(Tracker.ordered)
    subscriptions.map do |subscription|
      subscription.tracker.slice(:key, :name, :description, :section, :fields)
    end
  }

  tools do
    [
      Agents::LogEntryTool.new(user:),
      Agents::ListEntriesTool.new(user:),
      Agents::ModifyEntryTool.new(user:),
      Agents::DeleteEntryTool.new(user:)
    ]
  end
end
