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
      conversation = @user.agent_requests.find(@conversation_id) if @conversation_id.present?

      if @text.empty?
        return {
          entries: [], changed: [], deleted: [],
          reply: "Type what should be logged.",
          failed: false, conversation_id: conversation&.id
        }
      end

      if @user.agent_unlocks_on
        return {
          entries: [], changed: [], deleted: [],
          reply: "Tell Daybook unlocks on " \
          "#{@user.agent_unlocks_on.strftime("%A %-d %b")}.",
          failed: false,
          conversation_id: nil
        }
      end

      turns = conversation ? earlier_turns(conversation) : []
      provider = AgentRequest::PROVIDERS[@user.ai_provider]
      model = provider[:model]
      credits = conversation ? 0 : provider[:credits]
      request = @user.agent_requests.create!(
        provider: @user.ai_provider, model:,
        message: @text, conversation:, credits:
      )

      # Renders app/prompts/daybook_agent/instructions.txt.erb (found by the agent's class name)
      # with today's date and the user's trackers, as the chat's system message. It's sent with
      # every round-trip of the tool loop and saved as the first entry of the transcript.
      chat = DaybookAgent.chat(
        user: @user,
        agent_request: request,
        provider: @user.ai_provider.to_sym,
        model:
      )
      replay(chat, turns)
      entries = chat.tools[:log_entry].entries
      changed = chat.tools[:modify_entry].entries
      deleted = chat.tools[:delete_entry].entries

      begin
        response = chat.ask(@text)
      rescue RubyLLM::Error, Faraday::Error => error
        request.update!(
          error: "#{error.class}: #{error.message}".first(255),
          credits: 0, **usage(chat)
        )
        return {
          entries:, changed:, deleted:, reply: nil, failed: true,
          conversation_id: conversation&.id
        }
      end
      request.update!(reply: response.content, **usage(chat))
      asked = chat.tools[:ask_user].question.present?

      { entries:, changed:, deleted:, reply: response.content, failed: false,
        conversation_id: (request.conversation_id || request.id if asked) }
    end

    private
      def earlier_turns(conversation)
        [ conversation, *conversation.follow_ups.where(error: nil).order(:id) ]
      end

      def replay(chat, turns)
        turns.each do |turn|
          chat.add_message(role: :user, content: turn.message)
          chat.add_message(role: :assistant, content: turn.reply)
        end
      end

      def usage(chat)
        {
          transcript: chat.messages.map(&:to_h),
          input_tokens: chat.tokens.input,
          output_tokens: chat.tokens.output,
          cost: chat.cost.total
        }
      end
  end
end
