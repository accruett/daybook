require "rails_helper"

RSpec.describe Mcp::ModifyEntryTool, type: :request do
  include_context "MCP client"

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

  it "refuses a bare time for a datetime field and keeps the stored value" do
    sleep = create(:tracker, name: "Sleep", fields: [
      { key: "woke_at", label: "Woke up", type: "datetime", required: true }
    ])
    stored = { "woke_at" => "2026-10-08T06:30:00+05:30" }
    sleep_entry = create(:entry, data: stored,
      tracker_subscription: create(:tracker_subscription, user:, tracker: sleep))

    expect(error_text(modify_entry(entry_id: sleep_entry.id, data: { woke_at: "07:00" })))
      .to include("must be a date and time")
    expect(sleep_entry.reload.data).to eq(stored)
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

  it "moves the entry to another day" do
    result = modify_entry(entry_id: entry.id, logged_on: (Date.current - 3).iso8601)

    expect(result["structuredContent"]["entry"]["logged_on"]).to eq((Date.current - 3).iso8601)
    expect(entry.reload).to have_attributes(logged_on: Date.current - 3, source: "web",
      data: { "duration" => 30, "place" => "Park" })
  end

  it "refuses a day that can't be logged or isn't real" do
    expect(error_text(modify_entry(entry_id: entry.id, logged_on: Date.tomorrow.iso8601)))
      .to eq("logged_on isn't a day you can log")
    expect(error_text(modify_entry(entry_id: entry.id, logged_on: "2026-02-30")))
      .to eq("logged_on 2026-02-30 isn't a real date.")
    expect(entry.reload.logged_on).to eq(Date.current - 1)
  end

  it "moves datetime values it isn't sent with the entry" do
    sleep = create(:tracker, name: "Sleep", fields: [
      { key: "woke_at", label: "Woke up", type: "datetime", required: true }
    ])
    sleep_entry = create(:entry, data: { woke_at: "2026-10-08T06:30:00+05:30" },
      tracker_subscription: create(:tracker_subscription, user:, tracker: sleep,
        started_on: Date.current - 7))

    modify_entry(entry_id: sleep_entry.id, logged_on: (Date.current - 1).iso8601)

    expect(sleep_entry.reload.data).to eq("woke_at" => "2026-10-07T06:30:00+05:30")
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
