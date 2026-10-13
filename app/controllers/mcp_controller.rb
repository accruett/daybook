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

      response.headers["WWW-Authenticate"] = %(Bearer resource_metadata="#{resource_metadata_url}")
      head :unauthorized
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
