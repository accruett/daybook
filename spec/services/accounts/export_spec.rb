require "rails_helper"

RSpec.describe Accounts::Export, type: :service do
  let(:user) do
    create(:user, name: "Asha Rao", email_address: "asha@example.com", ai_provider: "anthropic",
      last_active_at: Time.zone.local(2026, 10, 18, 9))
  end
  let(:other_user) { create(:user) }
  let(:application) do
    Doorkeeper::Application.create!(name: "Claude", confidential: false,
      redirect_uri: "https://claude.example.com/cb")
  end
  let(:deep_work) { create(:tracker, key: "deep_work", name: "Deep work") }
  let(:reading) { create(:tracker, :custom, user:, key: "reading", name: "Reading") }

  def export
    described_class.call(user)
  end

  before do
    subscription = create(:tracker_subscription, user:, tracker: deep_work,
      started_on: Date.new(2026, 10, 1))
    create(:tracker_subscription, :inactive, user:, tracker: reading,
      started_on: Date.new(2026, 10, 5))
    create(:entry, tracker_subscription: subscription, logged_on: Date.new(2026, 10, 18),
      data: { duration: 90 }, note: "Focused", source: "mcp")
    create(:entry, tracker_subscription: create(:tracker_subscription, user: other_user))
    user.sessions.create!(ip_address: "203.0.113.5", user_agent: "Mozilla/5.0 (Macintosh; " \
      "Intel Mac OS X 10_15_7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/141.0 Safari/537.36")
    OauthAccessToken.create!(application:, resource_owner_id: user.id, scopes: "mcp",
      expires_in: 1.hour, connected_at: Time.zone.local(2026, 10, 10, 9))
    create(:agent_request, user:, credits: 3, message: "slept 7h", reply: "Logged Sleep.")
    create(:agent_request, user: other_user, message: "not mine")
  end

  it "includes the account" do
    user.update!(getting_started: { skipped_steps: %w[finance] })

    expect(export[:account]).to include("name" => "Asha Rao",
      "email_address" => "asha@example.com", "username" => nil, "ai_provider" => "anthropic",
      "last_active_at" => Time.zone.local(2026, 10, 18, 9),
      "getting_started" => { "skipped_steps" => %w[finance] }, "reminders_on" => false)
  end

  it "includes the username of an account without an email" do
    no_email = create(:user, :no_email, username: "calm-otter-4821")

    expect(described_class.call(no_email)[:account])
      .to include("username" => "calm-otter-4821", "email_address" => nil)
  end

  it "includes every subscribed tracker, with fields only for the user's own" do
    expect(export[:trackers]).to eq([
      { key: "deep_work", name: "Deep work", section: "habit", built_in: true, active: true,
        started_on: Date.new(2026, 10, 1) },
      { key: "reading", name: "Reading", section: "habit", built_in: false, active: false,
        started_on: Date.new(2026, 10, 5), fields: reading.fields }
    ])
  end

  it "includes only the user's entries" do
    expect(export[:entries]).to contain_exactly(include(tracker_key: "deep_work",
      logged_on: Date.new(2026, 10, 18), data: { "duration" => 90 }, note: "Focused",
      source: "mcp", source_id: nil))
  end

  it "includes the user's budgets" do
    create(:budget, user:, month: Date.new(2026, 10, 1), categories: { "Food" => 8000 })
    create(:budget, user: other_user)

    expect(export[:budgets].as_json).to eq([ { "month" => "2026-10-01", "amount" => 30_000.0,
      "categories" => { "Food" => 8000 } } ])
  end

  it "includes devices, connected apps and Accru AI requests" do
    result = export

    expect(result[:devices]).to contain_exactly(include(device_name: "Chrome on Macintosh",
      ip_address: "203.0.113.5"))
    expect(result[:connected_apps])
      .to eq([ { name: "Claude", connected_at: Time.zone.local(2026, 10, 10, 9) } ])
    expect(result[:tell_daybook_requests]).to contain_exactly(include(
      "id" => user.agent_requests.sole.id, "provider" => "anthropic", "credits" => 3,
      "message" => "slept 7h", "reply" => "Logged Sleep.", "asked" => false))
  end

  it "includes recovery codes as dates only" do
    create(:recovery_code, user:, used_at: Time.zone.local(2026, 10, 12, 9))

    expect(export[:recovery_codes].sole.keys).to eq(%w[ created_at used_at ])
    expect(export[:recovery_codes].sole["used_at"]).to eq(Time.zone.local(2026, 10, 12, 9))
  end

  it "leaves out disconnected apps" do
    user.access_tokens.update_all(revoked_at: Time.current)

    expect(export[:connected_apps]).to eq([])
  end
end
