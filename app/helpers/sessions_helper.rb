module SessionsHelper
  def device_name(session)
    user_agent = UserAgent.parse(session.user_agent.to_s)

    if user_agent.platform
      "#{user_agent.browser} on #{user_agent.platform}"
    else
      "Unknown browser"
    end
  end
end
