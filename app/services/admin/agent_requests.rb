module Admin
  class AgentRequests
    def self.call(from:, to:, provider:)
      new(from:, to:, provider:).call
    end

    def initialize(from:, to:, provider:)
      @from = from
      @to = to
      @provider = provider
    end

    def call
      conversations = scope.includes(:user, :follow_ups).order(created_at: :desc)
        .map { |conversation| Admin::Conversation.call(conversation) }
      costs = conversations.map { |conversation| conversation[:cost] }

      {
        from: @from,
        to: @to,
        provider: @provider,
        conversations:,
        totals: {
          conversations: conversations.size,
          turns: conversations.sum { |conversation| conversation[:turns] },
          input_tokens: conversations.sum { |conversation| conversation[:input_tokens] },
          output_tokens: conversations.sum { |conversation| conversation[:output_tokens] },
          cost: (costs.sum if costs.all?)
        }
      }
    end

    private
      def scope
        requests = AgentRequest.where(conversation_id: nil,
          created_at: @from.beginning_of_day..@to.end_of_day)
        if @provider
          requests.where(provider: @provider)
        else
          requests
        end
      end
  end
end
