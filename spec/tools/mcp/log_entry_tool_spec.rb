require "rails_helper"

RSpec.describe Mcp::LogEntryTool, type: :request do
  include_context "MCP client"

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

  it "tells the AI app to estimate optional fields the tracker says an AI can estimate" do
    expect(described_class.description).to include("description says an AI can estimate them")
  end

  it "tells the AI app not to guess text fields or copy the whole message into the note" do
    expect(described_class.description)
      .to include("never a guess", "never their whole message")
  end

  it "refuses a bare time for a datetime field" do
    sleep = create(:tracker, name: "Sleep", fields: [
      { key: "woke_at", label: "Woke up", type: "datetime", required: true }
    ])
    create(:tracker_subscription, user:, tracker: sleep)

    expect(error_text(log_entry(tracker_key: sleep.key, data: { woke_at: "06:30" })))
      .to include("must be a date and time")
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
