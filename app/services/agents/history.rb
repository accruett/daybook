module Agents
  class History
    def self.call(user)
      new(user).call
    end

    def initialize(user)
      @user = user
    end

    def call
      open = @user.open_agent_conversation
      with_entries = { entries: { tracker_subscription: :tracker } }
      chats = @user.agent_requests.where(conversation_id: nil, created_at: 30.days.ago..)
        .includes(with_entries, follow_ups: with_entries).order(id: :desc)
        .map { |conversation| chat(conversation, conversation == open) }

      { days: chats.group_by { |chat| chat[:at].to_date }
        .map { |date, day_chats| { date:, chats: day_chats } } }
    end

    private
      def chat(conversation, waiting)
        turns = [ conversation, *conversation.follow_ups.sort_by(&:id) ]
        {
          id: conversation.id,
          message: conversation.message,
          reply: turns.last.reply,
          at: conversation.created_at,
          messages: turns.size,
          state: state(turns.last, waiting),
          entries: turns.flat_map(&:entries)
        }
      end

      def state(last, waiting)
        if waiting
          :waiting
        elsif last.error
          :failed
        elsif last.asked?
          :unanswered
        else
          :done
        end
      end
  end
end
