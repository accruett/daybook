module Oauth
  class TokensController < Doorkeeper::TokensController
    before_action :refuse_expired_connection, only: :create

    private
      def refuse_expired_connection
        return unless params[:grant_type] == "refresh_token"

        token = OauthAccessToken.by_refresh_token(params[:refresh_token])
        if token&.connection_expired?
          render status: :bad_request, json: {
            error: "invalid_grant", error_description: OauthAccessToken::CONNECTION_EXPIRED_MESSAGE
          }
        end
      end
  end
end
