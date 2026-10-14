class McpController < ActionController::API
  before_action :authenticate

  def handle
    status, transport_headers, body = transport.handle_request(request)

    self.status = status
    headers.merge!(transport_headers)
    self.response_body = body
  end

  private
    def authenticate
      return if doorkeeper_token&.acceptable?([ :mcp ])

      response.headers["WWW-Authenticate"] = bearer_challenge
      head :unauthorized
    end

    def bearer_challenge
      challenge = %(Bearer resource_metadata="#{oauth_protected_resource_url}", scope="mcp")

      if doorkeeper_token.nil?
        challenge
      else
        %(#{challenge}, error="invalid_token")
      end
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
          user: doorkeeper_token.user
        }
      )
    end
end
