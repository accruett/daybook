require "rails_helper"

RSpec.describe Agents::LogEntryTool, type: :model do
  include ActiveSupport::Testing::TimeHelpers

  let(:user) { create(:user) }
  let(:tracker) { create(:tracker, name: "Coding") }
  let!(:subscription) do
    create(:tracker_subscription, user:, tracker:, started_on: Date.new(2026, 10, 5))
  end
  let(:agent_request) { create(:agent_request, user:) }
  let(:tool) { described_class.new(user:, agent_request:) }

  around { |example| travel_to(Time.zone.local(2026, 10, 8, 18)) { example.run } }

  it "logs an entry for today" do
    result = tool.call(tracker_key: tracker.key, data: { "duration" => 90 }, note: "Rails")

    expect(result).to eq('Logged Coding for 2026-10-08: {"duration":90}. If the message ' \
      "mentions something else that's missing a required value, call ask_user before replying.")
    expect(subscription.entries.sole).to have_attributes(logged_on: Date.new(2026, 10, 8),
      data: { "duration" => 90 }, note: "Rails", source: "agent", source_id: agent_request.id)
    expect(tool.entries).to eq(subscription.entries.to_a)
  end

  it "logs an entry for an earlier day" do
    tool.call(tracker_key: tracker.key, data: { "duration" => 30 }, logged_on: "2026-10-06")

    expect(subscription.entries.sole.logged_on).to eq(Date.new(2026, 10, 6))
  end

  it "returns the validation errors for the model to fix" do
    result = tool.call(tracker_key: tracker.key, data: {})

    expect(result).to eq(error: "data.duration can't be blank")
    expect(subscription.entries).to be_empty
    expect(tool.entries).to be_empty
  end

  it "refuses data that isn't an object" do
    result = tool.call(tracker_key: tracker.key, data: '{"duration":30}')

    expect(result).to eq(error: "data must be an object keyed by the tracker's field keys.")
    expect(subscription.entries).to be_empty
  end

  it "refuses a tracker the user hasn't switched on" do
    subscription.update!(active: false)

    expect(tool.call(tracker_key: tracker.key, data: { "duration" => 30 }))
      .to eq(error: "No tracker has key #{tracker.key}.")
  end

  it "refuses another user's tracker" do
    other_user = create(:user)
    other_tool = described_class.new(user: other_user,
      agent_request: create(:agent_request, user: other_user))

    expect(other_tool.call(tracker_key: tracker.key, data: { "duration" => 30 }))
      .to eq(error: "No tracker has key #{tracker.key}.")
  end

  it "refuses a date that doesn't exist" do
    expect(tool.call(tracker_key: tracker.key, data: { "duration" => 30 }, logged_on: "2026-02-30"))
      .to eq(error: "logged_on 2026-02-30 isn't a real date.")
  end
end
