class McpController < ActionController::API
  before_action :authenticate

  def handle
    status, headers, body = transport.handle_request(request)

    self.status = status
    self.headers.merge!(headers)
    self.response_body = body
  end

  private
    def authenticate
      return if doorkeeper_token&.acceptable?([ :mcp ])

      response.headers["WWW-Authenticate"] = bearer_challenge
      head :unauthorized
    end

    def bearer_challenge
      challenge = %(Bearer resource_metadata="#{resource_metadata_url}", scope="mcp")

      if doorkeeper_token.nil?
        challenge
      elsif doorkeeper_token.connection_expired?
        message = OauthAccessToken::CONNECTION_EXPIRED_MESSAGE
        %(#{challenge}, error="invalid_token", error_description="#{message}")
      else
        %(#{challenge}, error="invalid_token")
      end
    end

    def resource_metadata_url
      "#{request.base_url}/.well-known/oauth-protected-resource"
    end

    def transport
      MCP::Server::Transports::StreamableHTTPTransport.new(
        server,
        stateless: true,
        enable_json_response: true,
        serve_subscriptions_listen: false,
        dns_rebinding_protection: false
      )
    end

    def server
      MCP::Server.new(
        name: "daybook",
        title: "Daybook",
        tools: [ ListTrackersTool, LogEntryTool ],
        server_context: {
          user: User.find(doorkeeper_token.resource_owner_id)
        }
      )
    end
end
