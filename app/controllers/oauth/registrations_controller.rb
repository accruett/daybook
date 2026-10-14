module Oauth
  class RegistrationsController < ActionController::API
    rate_limit to: 10, within: 1.minute, only: :create

    def create
      client = Doorkeeper::Application.new(
        name: registration_params[:client_name].presence&.truncate(100) || redirect_host,
        redirect_uri: redirect_uris.join("\n"),
        confidential: false
      )

      if client.save
        render json: registration_json(client), status: :created
      else
        render json: { error: error_code(client),
          error_description: client.errors.full_messages.to_sentence }, status: :bad_request
      end
    end

    private
      def registration_params
        params.permit(:client_name, redirect_uris: [])
      end

      def redirect_uris
        registration_params.fetch(:redirect_uris, [])
      end

      def redirect_host
        URI.parse(redirect_uris.first.to_s).host
      rescue URI::InvalidURIError
        nil
      end

      def registration_json(client)
        {
          client_id: client.uid,
          client_name: client.name,
          redirect_uris: client.redirect_uri.split,
          grant_types: [ "authorization_code", "refresh_token" ],
          response_types: [ "code" ],
          token_endpoint_auth_method: "none",
          client_id_issued_at: client.created_at.to_i
        }
      end

      def error_code(client)
        if client.errors.include?(:redirect_uri)
          "invalid_redirect_uri"
        else
          "invalid_client_metadata"
        end
      end
  end
end
