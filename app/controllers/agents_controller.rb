class AgentsController < ApplicationController
  before_action :require_ai_provider

  def new
  end

  def create
    @text = params[:text].to_s.first(500)
    result = Agents::Ask.call(user: Current.user, text: @text)
    updated = result[:entries] + result[:changed] + result[:deleted]
    trackers = updated.map { |entry| entry.tracker.name }.uniq.to_sentence

    if result[:failed] && trackers.present?
      refresh_page alert: "Updated #{trackers}, then Tell Daybook stopped. " \
        "Check your entries before trying again."
    elsif result[:failed]
      @message = "Tell Daybook isn't available right now. Try again in a while."
      render :new, status: :unprocessable_entity
    elsif trackers.present?
      refresh_page notice: result[:reply].presence || "Updated #{trackers}."
    else
      @message = result[:reply].presence || "Nothing was logged, changed or deleted."
      render :new, status: :unprocessable_entity
    end
  end

  private
    def require_ai_provider
      head :not_found if Current.user.ai_provider.nil?
    end
end
