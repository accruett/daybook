require "rails_helper"

RSpec.describe "Well-known OAuth metadata", type: :request do
  it "describes the authorization server" do
    get "/.well-known/oauth-authorization-server"

    expect(response).to have_http_status(:ok)
    expect(response.parsed_body).to include(
      "issuer" => "http://www.example.com",
      "authorization_endpoint" => "http://www.example.com/oauth/authorize",
      "token_endpoint" => "http://www.example.com/oauth/token",
      "registration_endpoint" => "http://www.example.com/oauth/register",
      "revocation_endpoint" => "http://www.example.com/oauth/revoke",
      "grant_types_supported" => [ "authorization_code", "refresh_token" ],
      "code_challenge_methods_supported" => [ "S256" ],
      "token_endpoint_auth_methods_supported" => [ "none" ],
      "scopes_supported" => [ "mcp" ],
      "op_policy_uri" => "http://www.example.com/privacy",
      "op_tos_uri" => "http://www.example.com/terms"
    )
  end

  it "describes the MCP endpoint as a protected resource, also at the path-suffixed URL" do
    [ "/.well-known/oauth-protected-resource", "/.well-known/oauth-protected-resource/mcp" ]
      .each do |path|
        get path

        expect(response.parsed_body).to eq(
          "resource" => "http://www.example.com/mcp",
          "resource_name" => "Daybook by Accruett",
          "authorization_servers" => [ "http://www.example.com" ],
          "scopes_supported" => [ "mcp" ],
          "bearer_methods_supported" => [ "header" ]
        )
      end
  end
end
