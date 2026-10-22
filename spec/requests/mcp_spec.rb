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
        "key" => expense.key, "name" => "Expense", "description" => "Something worth tracking.",
        "section" => "finance",
        "fields" => [ { "key" => "amount", "label" => "Amount", "type" => "money",
          "required" => true } ]
      )
      expect(JSON.parse(result.dig("content", 0, "text"))).to eq(result["structuredContent"])
    end
  end

  describe "list_entries" do
    let(:coding) { create(:tracker, name: "Coding") }
    let(:subscription) do
      create(:tracker_subscription, user:, tracker: coding, started_on: Date.current - 30)
    end

    def list_entries(arguments = {})
      rpc("tools/call", { name: "list_entries", arguments: })
      response.parsed_body["result"]
    end

    def entry_on(days_ago, subscription: self.subscription, note: nil)
      create(:entry, tracker_subscription: subscription, logged_on: Date.current - days_ago, note:)
    end

    def error_text(result)
      expect(result["isError"]).to be(true)
      result.dig("content", 0, "text")
    end

    it "lists the last 7 days, newest day and entry first" do
      older = entry_on(6, note: "Rails")
      earlier_today = entry_on(0)
      later_today = entry_on(0)
      entry_on(7)

      result = list_entries

      content = result["structuredContent"]
      expect(result["isError"]).to be(false)
      expect(content).to include("from" => (Date.current - 6).iso8601,
        "to" => Date.current.iso8601)
      expect(content["entries"].pluck("id")).to eq([ later_today.id, earlier_today.id, older.id ])
      expect(content["entries"].last).to eq(
        "id" => older.id, "tracker_key" => coding.key, "tracker" => "Coding",
        "logged_on" => (Date.current - 6).iso8601, "data" => { "duration" => 45 },
        "note" => "Rails"
      )
      expect(JSON.parse(result.dig("content", 0, "text"))).to eq(content)
    end

    it "lists a chosen range" do
      inside = entry_on(10)
      entry_on(9)
      entry_on(12)

      result = list_entries(from: (Date.current - 11).iso8601, to: (Date.current - 10).iso8601)

      expect(result.dig("structuredContent", "entries").pluck("id")).to eq([ inside.id ])
    end

    it "narrows to one tracker, including a switched-off one" do
      sleep_tracker = create(:tracker, name: "Sleep")
      sleep_subscription = create(:tracker_subscription, user:, tracker: sleep_tracker,
        started_on: Date.current - 30)
      slept = entry_on(1, subscription: sleep_subscription)
      sleep_subscription.update!(active: false)
      entry_on(1)

      result = list_entries(tracker_key: sleep_tracker.key)

      expect(result.dig("structuredContent", "entries").pluck("id")).to eq([ slept.id ])
    end

    it "leaves out other users' entries" do
      create(:entry)

      expect(list_entries.dig("structuredContent", "entries")).to be_empty
    end

    it "refuses from after to" do
      result = list_entries(from: Date.current.iso8601, to: (Date.current - 1).iso8601)

      expect(error_text(result))
        .to eq("from #{Date.current.iso8601} is after to #{(Date.current - 1).iso8601}.")
    end

    it "refuses more than 14 days at a time" do
      expect(list_entries(from: (Date.current - 13).iso8601)["isError"]).to be(false)
      expect(error_text(list_entries(from: (Date.current - 14).iso8601)))
        .to eq("Ask for 14 days or fewer at a time.")
    end

    it "refuses a date that doesn't exist" do
      expect(error_text(list_entries(to: "2026-02-30"))).to eq("from and to must be real dates.")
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
      expect { result = log_entry(tracker_key: coding.key, data: { duration: 90 }, note: "Rails") }
        .to change(subscription.entries, :count).by(1)

      entry = subscription.entries.last
      expect(result["isError"]).to be(false)
      expect(result["structuredContent"]).to eq("entry" => {
        "id" => entry.id, "tracker" => "Coding", "logged_on" => Date.current.iso8601,
        "data" => { "duration" => 90 }, "note" => "Rails"
      })
      expect(entry).to have_attributes(data: { "duration" => 90 }, source: "mcp")
    end

    it "back-dates a finance entry" do
      expense = create(:tracker, :finance, name: "Expense")
      create(:tracker_subscription, user:, tracker: expense)

      result = log_entry(tracker_key: expense.key, data: { amount: 250.5 },
        logged_on: 10.days.ago.to_date.iso8601)

      expect(result.dig("structuredContent", "entry"))
        .to include("logged_on" => 10.days.ago.to_date.iso8601, "data" => { "amount" => 250.5 })
    end

    it "refuses a habit day before the tracker was switched on" do
      result = log_entry(tracker_key: coding.key, data: { duration: 30 },
        logged_on: 1.day.ago.to_date.iso8601)

      expect(error_text(result)).to eq("logged_on isn't a day you can log")
    end

    it "explains invalid data so the AI can retry" do
      result = log_entry(tracker_key: coding.key, data: { mood: "great" })

      expect(error_text(result)).to include("data.duration", "data has unknown fields: mood")
      expect(subscription.entries).to be_empty
    end

    it "refuses a date that doesn't exist" do
      result = log_entry(tracker_key: coding.key, data: { duration: 30 }, logged_on: "2026-02-30")

      expect(error_text(result)).to eq("logged_on 2026-02-30 isn't a real date.")
    end

    it "refuses arguments that don't match the schema" do
      result = log_entry(tracker_key: coding.key, data: { duration: 30 }, logged_on: "today")

      expect(result["isError"]).to be(true)
      expect(subscription.entries).to be_empty
    end

    it "refuses a switched-off tracker or someone else's" do
      sleep_tracker = create(:tracker, name: "Sleep")
      create(:tracker_subscription, :inactive, user:, tracker: sleep_tracker)
      other = create(:tracker_subscription).tracker

      [ sleep_tracker, other ].each do |tracker|
        result = log_entry(tracker_key: tracker.key, data: { duration: 30 })

        expect(error_text(result)).to eq(
          "No switched-on tracker has key #{tracker.key}. Call list_trackers for keys."
        )
      end
      expect(Entry.count).to eq(0)
    end
  end

  describe "modify_entry" do
    let(:workout) do
      create(:tracker, name: "Workout", fields: [
        { key: "duration", label: "Duration", type: "duration", required: true },
        { key: "place", label: "Place", type: "text", required: false }
      ])
    end
    let(:subscription) do
      create(:tracker_subscription, user:, tracker: workout, started_on: Date.current - 7)
    end
    let!(:entry) do
      create(:entry, tracker_subscription: subscription, logged_on: Date.current - 1,
        data: { duration: 30, place: "Park" }, note: "Easy", source: "web")
    end

    def modify_entry(arguments)
      rpc("tools/call", { name: "modify_entry", arguments: })
      response.parsed_body["result"]
    end

    def error_text(result)
      expect(result["isError"]).to be(true)
      result.dig("content", 0, "text")
    end

    it "changes only the values it's given" do
      result = modify_entry(entry_id: entry.id, data: { duration: 45 })

      expect(result["isError"]).to be(false)
      expect(result["structuredContent"]).to eq("entry" => {
        "id" => entry.id, "tracker" => "Workout", "logged_on" => (Date.current - 1).iso8601,
        "data" => { "duration" => 45, "place" => "Park" }, "note" => "Easy"
      })
      expect(entry.reload).to have_attributes(data: { "duration" => 45, "place" => "Park" },
        note: "Easy", source: "web", logged_on: Date.current - 1)
    end

    it "changes only the note" do
      modify_entry(entry_id: entry.id, note: "Hard")

      expect(entry.reload).to have_attributes(data: { "duration" => 30, "place" => "Park" },
        note: "Hard")
    end

    it "clears an optional value and the note when sent blank" do
      modify_entry(entry_id: entry.id, data: { place: "" }, note: "")

      expect(entry.reload).to have_attributes(data: { "duration" => 30 }, note: nil)
    end

    it "refuses to clear a required value or store an invalid one" do
      expect(error_text(modify_entry(entry_id: entry.id, data: { duration: "" })))
        .to eq("data.duration can't be blank")
      expect(error_text(modify_entry(entry_id: entry.id, data: { duration: -5 })))
        .to include("data.duration")
      expect(entry.reload.data).to eq("duration" => 30, "place" => "Park")
    end

    it "changes an entry on a switched-off tracker" do
      subscription.update!(active: false)

      expect(modify_entry(entry_id: entry.id, data: { duration: 45 })["isError"]).to be(false)
      expect(entry.reload.data["duration"]).to eq(45)
    end

    it "refuses someone else's entry or an unknown id" do
      other = create(:entry)

      [ other.id, 0 ].each do |entry_id|
        expect(error_text(modify_entry(entry_id:, data: { duration: 10 })))
          .to eq("No entry has id #{entry_id}. Call list_entries for ids.")
      end
      expect(other.reload.data).to eq("duration" => 45)
    end
  end

  describe "delete_entry" do
    let(:workout) do
      create(:tracker, name: "Workout", fields: [
        { key: "duration", label: "Duration", type: "duration", required: true }
      ])
    end
    let(:subscription) do
      create(:tracker_subscription, user:, tracker: workout, started_on: Date.current - 7)
    end
    let!(:entry) do
      create(:entry, tracker_subscription: subscription, logged_on: Date.current - 1,
        data: { duration: 30 }, note: "Easy", source: "web")
    end

    def delete_entry(entry_id)
      rpc("tools/call", { name: "delete_entry", arguments: { entry_id: } })
      response.parsed_body["result"]
    end

    it "deletes the entry and returns what was deleted" do
      result = delete_entry(entry.id)

      expect(result["isError"]).to be(false)
      expect(result["structuredContent"]).to eq("deleted" => {
        "id" => entry.id, "tracker" => "Workout", "logged_on" => (Date.current - 1).iso8601,
        "data" => { "duration" => 30 }, "note" => "Easy"
      })
      expect(Entry.exists?(entry.id)).to be(false)
    end

    it "deletes an entry on a switched-off tracker" do
      subscription.update!(active: false)

      expect(delete_entry(entry.id)["isError"]).to be(false)
      expect(Entry.exists?(entry.id)).to be(false)
    end

    it "refuses someone else's entry or an unknown id" do
      other = create(:entry)

      [ other.id, 0 ].each do |entry_id|
        result = delete_entry(entry_id)

        expect(result["isError"]).to be(true)
        expect(result.dig("content", 0, "text"))
          .to eq("No entry has id #{entry_id}. Call list_entries for ids.")
      end
      expect(Entry.exists?(other.id)).to be(true)
    end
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
