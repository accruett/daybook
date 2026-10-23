module Agents
  class Ask
    def self.call(user:, text:, conversation_id: nil)
      new(user:, text:, conversation_id:).call
    end

    def initialize(user:, text:, conversation_id:)
      @user = user
      @text = text.to_s.strip
      @conversation_id = conversation_id
    end

    def call
      open = @user.open_agent_conversation
      conversation = open if open && open.id.to_s == @conversation_id.to_s

      if @text.empty?
        return {
          entries: [], changed: [], deleted: [],
          reply: "Type what should be logged.",
          failed: false, conversation_id: conversation&.id
        }
      end

      turns = conversation ? earlier_turns(conversation) : []
      provider = AgentRequest::PROVIDERS[@user.ai_provider]
      model = provider[:model]
      credits = conversation ? 0 : provider[:credits]
      request = @user.with_lock do
        if enough_credits?(credits)
          @user.agent_requests.create!(
            provider: @user.ai_provider, model:,
            message: @text, conversation:, credits:
          )
        end
      end
      if request.nil?
        return {
          entries: [], changed: [], deleted: [],
          reply: out_of_credits_reply(credits),
          failed: false, conversation_id: nil
        }
      end

      # Renders app/prompts/daybook_agent/instructions.txt.erb (found by the agent's class name)
      # with today's date and the user's trackers, as the chat's system message. It's sent with
      # every round-trip of the tool loop and saved as the first entry of the transcript.
      chat = DaybookAgent.chat(
        user: @user,
        agent_request: request,
        provider: @user.ai_provider.to_sym,
        model:,
        assume_model_exists: true
      )
      replay(chat, turns)
      entries = chat.tools[:log_entry].entries
      changed = chat.tools[:modify_entry].entries
      deleted = chat.tools[:delete_entry].entries
      tool_calls = 0
      chat.before_tool_call do
        tool_calls += 1
        raise RubyLLM::CancelledError if tool_calls > AgentRequest::MAX_TOOL_CALLS
      end

      asked = false
      begin
        reply = chat.ask(@text).content
        asked = chat.tools[:ask_user].question.present?
      rescue RubyLLM::CancelledError
        reply = "I've hit the limit of #{AgentRequest::MAX_TOOL_CALLS} actions for one message. " \
          "Please send the rest as a new message."
      rescue RubyLLM::Error, Faraday::Error => error
        request.update!(
          error: "#{error.class}: #{error.message}".first(255),
          credits: 0, **usage(chat, provider)
        )
        return {
          entries:, changed:, deleted:, reply: nil, failed: true,
          conversation_id: conversation&.id
        }
      end
      request.update!(reply:, asked:, **usage(chat, provider))

      { entries:, changed:, deleted:, reply:, failed: false,
        conversation_id: @user.open_agent_conversation&.id }
    end

    private
      def enough_credits?(credits)
        left = Agents::Credits.call(@user)
        left[:month_left] >= credits && left[:today_left] >= credits
      end

      def out_of_credits_reply(credits)
        left = Agents::Credits.call(@user)
        if left[:month_left] < credits
          "You've used this month's credits. They're back on " \
          "#{left[:month_resets_on].strftime("%A %-d %b")}."
        else
          "You've used today's credits. They're back tomorrow."
        end
      end

      def earlier_turns(conversation)
        [ conversation, *conversation.follow_ups.where(error: nil).order(:id) ]
      end

      def replay(chat, turns)
        turns.each do |turn|
          chat.add_message(role: :user, content: turn.message)
          chat.add_message(role: :assistant, content: turn.reply)
        end
      end

      def usage(chat, provider)
        model = RubyLLM::Model.new(id: provider[:model], provider: @user.ai_provider,
          pricing: provider[:pricing])
        tokens = chat.tokens

        {
          transcript: chat.messages.map(&:to_h),
          input_tokens: tokens.input,
          output_tokens: tokens.output,
          cost: model.cost_for(tokens).total
        }
      end

    # Old cost computations, kept to compare against:
    #
    # Committed: whole chat priced from ruby_llm's registry.
    #   cost: chat.cost.total
    #
    # Previous draft: Daybook's prices, but the chat's summed tokens priced once.
    #   cost: priced_model.cost_for(chat.tokens).total
    #
    #   def priced_model
    #     provider = AgentRequest::PROVIDERS[@user.ai_provider]
    #     RubyLLM::Model.new(id: provider[:model], provider: @user.ai_provider,
    #       pricing: provider[:pricing])
    #   end
  end
end
