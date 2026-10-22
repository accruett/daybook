RSpec.shared_context "MCP client" do
  let(:user) { create(:user) }
  let(:client) do
    Doorkeeper::Application.create!(name: "Claude", confidential: false,
      redirect_uri: "https://claude.ai/api/mcp/auth_callback")
  end
  let(:access_token) do
    OauthAccessToken.create!(application: client, resource_owner_id: user.id,
      scopes: "mcp", expires_in: 1.hour)
  end
  let(:headers) do
    { "Authorization" => "Bearer #{access_token.plaintext_token}",
      "Accept" => "application/json, text/event-stream" }
  end

  def rpc(method, params = {}, headers: self.headers)
    post mcp_path, headers:, as: :json, params: { jsonrpc: "2.0", id: 1, method:, params: }
  end
end
