class DaybookAgent < RubyLLM::Agent
  inputs :user, :agent_request
  max_output_tokens 512

  instructions trackers: -> {
    subscriptions = user.tracker_subscriptions.active.eager_load(:tracker).merge(Tracker.ordered)
    subscriptions.map do |subscription|
      subscription.tracker.slice(:key, :name, :description, :section, :fields)
    end
  }

  tools do
    [
      Agents::LogEntryTool.new(user:, agent_request:),
      Agents::ListEntriesTool.new(user:),
      Agents::ModifyEntryTool.new(user:),
      Agents::DeleteEntryTool.new(user:),
      Agents::AskUserTool.new(last_turn: agent_request.conversation&.follow_ups_left == 0)
    ]
  end
end
