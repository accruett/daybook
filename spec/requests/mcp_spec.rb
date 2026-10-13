require "rails_helper"

RSpec.describe "MCP endpoint", type: :request do
  let(:user) { create(:user) }
  let(:client) do
    Doorkeeper::Application.create!(name: "Claude", confidential: false,
      redirect_uri: "https://claude.ai/api/mcp/auth_callback")
  end
  let(:access_token) do
    Doorkeeper::AccessToken.create!(application: client, resource_owner_id: user.id,
      scopes: "mcp", expires_in: 1.hour)
  end
  let(:headers) do
    { "Authorization" => "Bearer #{access_token.plaintext_token}",
      "Accept" => "application/json, text/event-stream" }
  end

  def rpc(method, params = {}, headers: self.headers)
    post mcp_path, headers:, as: :json, params: { jsonrpc: "2.0", id: 1, method:, params: }
  end

  def initialize_params
    { protocolVersion: "2025-06-18", capabilities: {},
      clientInfo: { name: "spec", version: "1.0" } }
  end

  it "asks for a token, pointing at the protected resource metadata" do
    rpc("initialize", initialize_params, headers: { "Accept" => "application/json" })

    expect(response).to have_http_status(:unauthorized)
    expect(response.headers["WWW-Authenticate"]).to eq(
      'Bearer resource_metadata="http://www.example.com/.well-known/oauth-protected-resource"'
    )
  end

  it "refuses an expired token" do
    access_token.update!(created_at: 2.hours.ago)

    rpc("initialize", initialize_params)

    expect(response).to have_http_status(:unauthorized)
  end

  it "refuses a revoked token" do
    access_token.revoke

    rpc("initialize", initialize_params)

    expect(response).to have_http_status(:unauthorized)
  end

  it "refuses a token passed in the query string" do
    post mcp_path(access_token: access_token.plaintext_token), as: :json,
      params: { jsonrpc: "2.0", id: 1, method: "initialize", params: initialize_params }

    expect(response).to have_http_status(:unauthorized)
  end

  it "initializes with a valid token" do
    rpc("initialize", initialize_params)

    expect(response).to have_http_status(:ok)
    expect(response.parsed_body["result"]).to include("protocolVersion" => "2025-06-18")
    expect(response.parsed_body.dig("result", "serverInfo")).to include("name" => "daybook")
    expect(response.headers["Mcp-Session-Id"]).to be_nil
  end

  it "lists no tools yet" do
    rpc("tools/list")

    expect(response.parsed_body.dig("result", "tools")).to eq([])
  end

  it "accepts notifications" do
    post mcp_path, headers:, as: :json,
      params: { jsonrpc: "2.0", method: "notifications/initialized" }

    expect(response).to have_http_status(:accepted)
  end
end
