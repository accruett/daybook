require "rails_helper"

RSpec.describe "MCP endpoint", type: :request do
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

  it "asks to sign in again once the connection is past 90 days" do
    access_token.update!(created_at: 2.hours.ago, connected_at: 91.days.ago)

    rpc("initialize", initialize_params)

    expect(response).to have_http_status(:unauthorized)
    expect(response.headers["WWW-Authenticate"]).to end_with(
      'error="invalid_token", error_description="This connection to Daybook expired after ' \
      '90 days. Sign in again to reconnect."'
    )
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

  it "lists its tools" do
    rpc("tools/list")

    tools = response.parsed_body.dig("result", "tools")
    expect(tools.pluck("name")).to eq([ "list_trackers", "log_entry" ])
    expect(tools.first.dig("annotations", "readOnlyHint")).to be(true)
    expect(tools.second.dig("annotations", "readOnlyHint")).to be(false)
  end

  describe "list_trackers" do
    it "returns the user's switched-on trackers with their fields" do
      coding = create(:tracker, name: "Coding", position: 1)
      expense = create(:tracker, :finance, name: "Expense", position: 0)
      reading = create(:tracker, :custom, name: "Reading", user:, position: 2)
      [ coding, expense, reading ].each { create(:tracker_subscription, user:, tracker: it) }
      create(:tracker_subscription, :inactive, user:, tracker: create(:tracker, name: "Sleep"))
      create(:tracker_subscription, tracker: create(:tracker, name: "Someone else's"))

      rpc("tools/call", { name: "list_trackers", arguments: {} })

      result = response.parsed_body["result"]
      trackers = result.dig("structuredContent", "trackers")
      expect(result["isError"]).to be(false)
      expect(trackers.pluck("name")).to eq([ "Expense", "Coding", "Reading" ])
      expect(trackers.first).to eq(
        "id" => expense.id, "name" => "Expense", "description" => "Something worth tracking.",
        "section" => "finance",
        "fields" => [ { "key" => "amount", "label" => "Amount", "type" => "money",
          "required" => true } ]
      )
      expect(JSON.parse(result.dig("content", 0, "text"))).to eq(result["structuredContent"])
    end
  end

  it "accepts notifications" do
    post mcp_path, headers:, as: :json,
      params: { jsonrpc: "2.0", method: "notifications/initialized" }

    expect(response).to have_http_status(:accepted)
  end

  describe "log_entry" do
    let(:coding) { create(:tracker, name: "Coding") }
    let!(:subscription) { create(:tracker_subscription, user:, tracker: coding) }

    def log_entry(arguments)
      rpc("tools/call", { name: "log_entry", arguments: })
      response.parsed_body["result"]
    end

    def error_text(result)
      expect(result["isError"]).to be(true)
      result.dig("content", 0, "text")
    end

    it "logs a habit for today" do
      result = nil
      expect { result = log_entry(tracker_id: coding.id, data: { duration: 90 }, note: "Rails") }
        .to change(subscription.entries, :count).by(1)

      entry = subscription.entries.last
      expect(result["isError"]).to be(false)
      expect(result["structuredContent"]).to eq("entry" => {
        "id" => entry.id, "tracker" => "Coding", "logged_on" => Date.current.iso8601,
        "data" => { "duration" => 90 }, "note" => "Rails"
      })
      expect(entry.data).to eq("duration" => 90)
    end

    it "back-dates a finance entry" do
      expense = create(:tracker, :finance, name: "Expense")
      create(:tracker_subscription, user:, tracker: expense)

      result = log_entry(tracker_id: expense.id, data: { amount: 250.5 },
        logged_on: 10.days.ago.to_date.iso8601)

      expect(result.dig("structuredContent", "entry"))
        .to include("logged_on" => 10.days.ago.to_date.iso8601, "data" => { "amount" => 250.5 })
    end

    it "refuses a habit day before the tracker was switched on" do
      result = log_entry(tracker_id: coding.id, data: { duration: 30 },
        logged_on: 1.day.ago.to_date.iso8601)

      expect(error_text(result)).to eq("logged_on isn't a day you can log")
    end

    it "explains invalid data so the AI can retry" do
      result = log_entry(tracker_id: coding.id, data: { mood: "great" })

      expect(error_text(result)).to include("data.duration", "data has unknown fields: mood")
      expect(subscription.entries).to be_empty
    end

    it "refuses a date that doesn't exist" do
      result = log_entry(tracker_id: coding.id, data: { duration: 30 }, logged_on: "2026-02-30")

      expect(error_text(result)).to eq("logged_on 2026-02-30 isn't a real date.")
    end

    it "refuses arguments that don't match the schema" do
      result = log_entry(tracker_id: coding.id, data: { duration: 30 }, logged_on: "today")

      expect(result["isError"]).to be(true)
      expect(subscription.entries).to be_empty
    end

    it "refuses a switched-off tracker or someone else's" do
      sleep_tracker = create(:tracker, name: "Sleep")
      create(:tracker_subscription, :inactive, user:, tracker: sleep_tracker)
      other = create(:tracker_subscription).tracker

      [ sleep_tracker, other ].each do |tracker|
        result = log_entry(tracker_id: tracker.id, data: { duration: 30 })

        expect(error_text(result)).to eq(
          "No switched-on tracker has id #{tracker.id}. Call list_trackers for the ids."
        )
      end
      expect(Entry.count).to eq(0)
    end
  end
end
