module Settings
  class AiController < ApplicationController
    before_action :set_user, :set_credits

    def show
    end

    def update
      if @user.update(ai_provider: params.expect(user: :ai_provider)[:ai_provider].presence)
        redirect_to settings_ai_path, notice: notice_for(@user)
      else
        render :show, status: :unprocessable_entity
      end
    end

    private
      def set_user
        @user = User.find(Current.user.id)
      end

      def set_credits
        @credits = Agents::Credits.call(@user)
      end

      def notice_for(user)
        if user.ai_provider
          "Tell Daybook now uses #{AgentRequest::PROVIDERS[user.ai_provider][:name]}."
        else
          "Tell Daybook is off."
        end
      end
  end
end
