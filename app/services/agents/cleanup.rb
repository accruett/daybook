module Agents
  class Cleanup
    def self.call
      AgentRequest.where(created_at: ...30.days.ago)
        .update_all(message: nil, reply: nil, transcript: nil, error: nil)
    end
  end
end
