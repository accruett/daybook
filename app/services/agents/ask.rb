module Agents
  class Ask
    def self.call(user:, text:)
      new(user:, text:).call
    end

    def initialize(user:, text:)
      @user = user
      @text = text.to_s.strip
    end

    def call
      if @text.empty?
        return { entries: [], changed: [], deleted: [], reply: "Type what should be logged.",
          failed: false }
      end

      if @user.agent_unlocks_on
        return { entries: [], changed: [], deleted: [], reply: "Tell Daybook unlocks on " \
          "#{@user.agent_unlocks_on.strftime("%A %-d %b")}.", failed: false }
      end

      model = AgentRequest::PROVIDERS[@user.ai_provider][:model]
      request = @user.with_lock do
        if @user.agent_requests_left.positive?
          @user.agent_requests.create!(provider: @user.ai_provider, model:, message: @text)
        end
      end
      if request.nil?
        return { entries: [], changed: [], deleted: [], reply: "You've used today's " \
          "#{AgentRequest::DAILY_LIMIT} requests. Try again tomorrow.", failed: false }
      end

      # Renders app/prompts/daybook_agent/instructions.txt.erb (found by the agent's class name)
      # with today's date and the user's trackers, as the chat's system message. It's sent with
      # every round-trip of the tool loop and saved as the first entry of the transcript.
      chat = DaybookAgent.chat(
        user: @user,
        agent_request: request,
        provider: @user.ai_provider.to_sym,
        model:
      )
      entries = chat.tools[:log_entry].entries
      changed = chat.tools[:modify_entry].entries
      deleted = chat.tools[:delete_entry].entries

      begin
        response = chat.ask(@text)
      rescue RubyLLM::Error, Faraday::Error => error
        request.update!(error: "#{error.class}: #{error.message}".first(255), **conversation(chat))
        return { entries:, changed:, deleted:, reply: nil, failed: true }
      end
      request.update!(reply: response.content, **conversation(chat))

      { entries:, changed:, deleted:, reply: response.content, failed: false }
    end

    private
      def conversation(chat)
        {
          transcript: chat.messages.map(&:to_h),
          input_tokens: chat.tokens.input,
          output_tokens: chat.tokens.output,
          cost: chat.cost.total
        }
      end
  end
end
