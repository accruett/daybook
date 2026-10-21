module Agents
  class Credits
    def self.call(user)
      month = user.credits_month
      month_used = user.agent_requests.where(created_at: month.begin.beginning_of_day..)
        .sum(:credits)
      today_used = user.agent_requests.where(created_at: Time.current.all_day).sum(:credits)

      {
        month_left: User::MONTHLY_AGENT_CREDITS - month_used,
        today_left: User::DAILY_AGENT_CREDITS - today_used,
        month_resets_on: month.end
      }
    end
  end
end
