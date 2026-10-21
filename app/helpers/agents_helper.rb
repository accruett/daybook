module AgentsHelper
  def agent_suggestions(user)
    subscriptions = user.tracker_subscriptions.active.eager_load(:tracker).merge(Tracker.ordered)
    subscriptions.where.not(trackers: { suggestion: nil }).limit(3)
      .map { |subscription| subscription.tracker.suggestion }
  end

  def agent_credits_left_today(user)
    Agents::Credits.call(user).values_at(:month_left, :today_left).min
  end

  def chat_day(date)
    if date == Date.current
      "Today"
    elsif date == Date.yesterday
      "Yesterday"
    else
      l(date, format: "%a %-d %b")
    end
  end

  def chat_time(time)
    l(time, format: "%-l:%M %P")
  end
end
