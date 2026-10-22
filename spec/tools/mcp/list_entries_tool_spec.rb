require "rails_helper"

RSpec.describe Mcp::ListEntriesTool, type: :request do
  include_context "MCP client"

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
