class AgentsController < ApplicationController
  before_action :require_ai_provider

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
      streams << turbo_stream.refresh(request_id: nil) if done

      render turbo_stream: streams, status: answered ? :ok : :unprocessable_entity
    end
end
