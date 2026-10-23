module Admin
  class Conversation
    def self.call(conversation)
      turns = [ conversation, *conversation.follow_ups.sort_by(&:id) ]
      costs = turns.map(&:cost)

      {
        id: conversation.id,
        at: conversation.created_at,
        user: conversation.user,
        provider: conversation.provider,
        message: conversation.message,
        reply: turns.last.reply,
        turns: turns.size,
        input_tokens: turns.sum { |turn| turn.input_tokens.to_i },
        output_tokens: turns.sum { |turn| turn.output_tokens.to_i },
        cost: (costs.sum if costs.all?),
        failed: turns.last.error.present?
      }
    end
  end
end
