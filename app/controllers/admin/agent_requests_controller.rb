module Admin
  class AgentRequestsController < AdminController
    def index
      @result = Admin::AgentRequests.call(
        from: date_param(:from),
        to: date_param(:to),
        provider: params[:provider].presence_in(AgentRequest::PROVIDERS.keys)
      )
    end

    def show
      @conversation = AgentRequest.where(conversation_id: nil).find(params[:id])
      @turns = [ @conversation, *@conversation.follow_ups.order(:id) ]
      @summary = Admin::Conversation.call(@conversation)
    end

    private
      def date_param(key)
        ActiveModel::Type::Date.new.cast(params[key]) || Date.current
      end
  end
end
