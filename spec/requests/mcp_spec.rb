require "rails_helper"

RSpec.describe "MCP endpoint", type: :request do
  include_context "MCP client"

  def initialize_params
    { protocolVersion: "2025-06-18", capabilities: {},
      clientInfo: { name: "spec", version: "1.0" } }
  end

  it "asks for a token, pointing at the protected resource metadata" do
    rpc("initialize", initialize_params, headers: { "Accept" => "application/json" })

    expect(response).to have_http_status(:unauthorized)
    expect(response.headers["WWW-Authenticate"]).to eq(
      'Bearer resource_metadata="http://www.example.com/.well-known/oauth-protected-resource", ' \
      'scope="mcp"'
    )
  end

  it "refuses an expired token as invalid" do
    access_token.update!(created_at: 2.hours.ago)

    rpc("initialize", initialize_params)

    expect(response).to have_http_status(:unauthorized)
    expect(response.headers["WWW-Authenticate"]).to end_with('scope="mcp", error="invalid_token"')
  end

  it "refuses a revoked token as invalid" do
    access_token.revoke

    rpc("initialize", initialize_params)

    expect(response).to have_http_status(:unauthorized)
    expect(response.headers["WWW-Authenticate"]).to end_with('scope="mcp", error="invalid_token"')
  end

  it "refuses a token passed in the query string" do
    post mcp_path(access_token: access_token.plaintext_token), as: :json,
      params: { jsonrpc: "2.0", id: 1, method: "initialize", params: initialize_params }

    expect(response).to have_http_status(:unauthorized)
  end

  it "marks the user active on an authenticated call" do
    rpc("initialize", initialize_params)

    expect(user.reload.last_active_at).to be_within(1.second).of(Time.current)
  end

  it "leaves the user alone when the token is refused" do
    access_token.revoke

    rpc("initialize", initialize_params)

    expect(user.reload.last_active_at).to be_nil
  end

  it "initializes with a valid token" do
    rpc("initialize", initialize_params)

    expect(response).to have_http_status(:ok)
    expect(response.parsed_body["result"]).to include("protocolVersion" => "2025-06-18")
    expect(response.parsed_body.dig("result", "serverInfo")).to include("name" => "daybook",
      "title" => "Daybook by Accruett", "websiteUrl" => "http://www.example.com/")
    expect(response.headers["Mcp-Session-Id"]).to be_nil
  end

  it "lists its tools" do
    rpc("tools/list")

    tools = response.parsed_body.dig("result", "tools")
    expect(tools.pluck("name"))
      .to eq([ "list_trackers", "list_entries", "log_entry", "modify_entry", "delete_entry" ])
    expect(tools.pluck("annotations").pluck("readOnlyHint"))
      .to eq([ true, true, false, false, false ])
  end

  it "accepts notifications" do
    post mcp_path, headers:, as: :json,
      params: { jsonrpc: "2.0", method: "notifications/initialized" }

    expect(response).to have_http_status(:accepted)
  end

  describe "rate limit" do
    include ActiveSupport::Testing::TimeHelpers

    let(:store) { ActiveSupport::Cache::MemoryStore.new }

    before do
      allow(McpController.cache_store).to receive(:increment) do |*args, **options|
        store.increment(*args, **options)
      end
    end

    def headers_for(token)
      headers.merge("Authorization" => "Bearer #{token.plaintext_token}")
    end

    it "refuses the 61st request in a minute, then resets" do
      60.times { rpc("ping") }
      expect(response).to have_http_status(:ok)

      rpc("ping")

      expect(response).to have_http_status(:too_many_requests)
      expect(response.headers["Retry-After"]).to eq("60")
      expect(response.parsed_body).to eq(
        "jsonrpc" => "2.0", "id" => nil,
        "error" => {
          "code" => -32000,
          "message" => "Rate limit reached: 60 requests per minute. Wait a minute, then try again."
        }
      )

      travel 1.minute + 1.second
      rpc("ping")

      expect(response).to have_http_status(:ok)
    end

    it "counts every token of a user together, but not other users" do
      second_token = OauthAccessToken.create!(application: client, resource_owner_id: user.id,
        scopes: "mcp", expires_in: 1.hour)
      other_token = OauthAccessToken.create!(application: client,
        resource_owner_id: create(:user).id, scopes: "mcp", expires_in: 1.hour)
      60.times { rpc("ping") }

      rpc("ping", headers: headers_for(second_token))
      expect(response).to have_http_status(:too_many_requests)

      rpc("ping", headers: headers_for(other_token))
      expect(response).to have_http_status(:ok)
    end

    it "limits requests without a token by IP" do
      61.times { rpc("ping", headers: { "Accept" => "application/json" }) }

      expect(response).to have_http_status(:too_many_requests)
    end
  end

  it "reports an unexpected error with the request as context" do
    subscriber = Errors::Subscriber.new
    Rails.error.subscribe(subscriber)
    allow_any_instance_of(McpController).to receive(:transport).and_raise(NoMethodError, "boom")

    expect { rpc("tools/list") }.to raise_error(NoMethodError)

    expect(ErrorReport.last.context).to include("action" => "mcp#handle", "method" => "POST",
      "path" => "/mcp")
  ensure
    Rails.error.unsubscribe(subscriber)
  end
end
