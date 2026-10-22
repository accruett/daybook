class McpController < ActionController::API
  include ErrorContext

  rate_limit to: 60, within: 1.minute,
    by: -> { doorkeeper_token&.resource_owner_id || request.remote_ip },
    with: -> { render_rate_limited }
  before_action :authenticate

  def handle
    status, transport_headers, body = transport.handle_request(request)

    self.status = status
    headers.merge!(transport_headers)
    self.response_body = body
  end

  private
    def authenticate
      if doorkeeper_token&.acceptable?([ :mcp ])
        doorkeeper_token.user.mark_active
      else
        response.headers["WWW-Authenticate"] = bearer_challenge
        head :unauthorized
      end
    end

    def render_rate_limited
      response.headers["Retry-After"] = "60"
      render status: :too_many_requests, json: {
        jsonrpc: "2.0",
        id: nil,
        error: {
          code: -32000,
          message: "Rate limit reached: 60 requests per minute. Wait a minute, then try again."
        }
      }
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
        title: "Daybook by Accruett",
        description: "Daybook, a daily log for habits and finance, made by Accruett.",
        website_url: root_url,
        icons: [ { src: "#{root_url}icon.png", mime_type: "image/png", sizes: [ "512x512" ] } ],
        tools: [
          Mcp::ListTrackersTool,
          Mcp::ListEntriesTool,
          Mcp::LogEntryTool,
          Mcp::ModifyEntryTool,
          Mcp::DeleteEntryTool
        ],
        server_context: {
          user: doorkeeper_token.user
        }
      )
    end
end
