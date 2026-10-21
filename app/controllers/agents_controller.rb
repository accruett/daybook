class AgentsController < ApplicationController
  before_action :require_ai_provider, except: :index

  def index
    return render :off unless Current.user.agent_on?

    @history = Agents::History.call(Current.user)
  end

  def show
    conversation = Current.user.agent_requests.where(conversation_id: nil).find(params[:id])
    turns = [ conversation, *conversation.follow_ups.order(:id) ]
    open = conversation == Current.user.open_agent_conversation

    respond_to do |format|
      format.turbo_stream do
        render turbo_stream: [
          turbo_stream.update("agent-messages", partial: "agents/chat", locals: { turns:, open: }),
          turbo_stream.replace("agent-composer", partial: "agents/composer",
            locals: { text: nil, conversation_id: (conversation.id if open) })
        ]
      end
      format.html { redirect_to chats_path }
    end
  end

  def create
    @text = params[:text].to_s.first(500)
    result = Agents::Ask.call(
      user: Current.user,
      text: @text,
      conversation_id: params[:conversation_id]
    )
    updated = result[:entries] + result[:changed] + result[:deleted]
    trackers = updated.map { |entry| entry.tracker.name }.uniq.to_sentence

    if result[:failed] && trackers.present?
      answer result, "Updated #{trackers}, then Tell Daybook stopped. " \
        "Check your entries before trying again.", error: true
    elsif result[:failed]
      answer result, "Tell Daybook isn't available right now. Try again in a while.", error: true
    elsif trackers.present?
      answer result, result[:reply].presence || "Updated #{trackers}."
    else
      answer result, result[:reply].presence || "Nothing was logged, changed or deleted."
    end
  end

  private
    def require_ai_provider
      head :not_found if Current.user.ai_provider.nil?
    end

    def answer(result, reply, error: false)
      updated = result[:entries] + result[:changed]
      done = (updated + result[:deleted]).any?
      answered = done || (result[:conversation_id] && !result[:failed])
      streams = [
        turbo_stream.append("agent-messages", partial: "agents/reply",
          locals: { reply:, error:, updated:, deleted: result[:deleted] }),
        turbo_stream.replace("agent-status", partial: "agents/status"),
        turbo_stream.replace("agent-composer", partial: "agents/composer",
          locals: { text: (@text unless answered), conversation_id: result[:conversation_id] })
      ]
      streams << turbo_stream.refresh(request_id: nil) if answered

      render turbo_stream: streams, status: answered ? :ok : :unprocessable_entity
    end
end
