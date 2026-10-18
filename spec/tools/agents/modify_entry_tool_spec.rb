require "rails_helper"

RSpec.describe Agents::ModifyEntryTool, type: :model do
  include ActiveSupport::Testing::TimeHelpers

  let(:user) { create(:user) }
  let(:tracker) do
    create(:tracker, name: "Workout", fields: [
      { key: "duration", label: "Duration", type: "duration", required: true },
      { key: "place", label: "Place", type: "text", required: false }
    ])
  end
  let(:subscription) do
    create(:tracker_subscription, user:, tracker:, started_on: Date.new(2026, 10, 1))
  end
  let!(:entry) do
    create(:entry, tracker_subscription: subscription, logged_on: Date.new(2026, 10, 7),
      data: { duration: 30, place: "Park" }, note: "Easy", source: "web")
  end
  let(:tool) { described_class.new(user:) }

  around { |example| travel_to(Time.zone.local(2026, 10, 8, 18)) { example.run } }

  it "changes only the values it's given" do
    result = tool.call(entry_id: entry.id, data: { "duration" => 45 })

    expect(result).to eq('Changed Workout for 2026-10-07: {"place":"Park","duration":45}')
    expect(entry.reload).to have_attributes(data: { "duration" => 45, "place" => "Park" },
      note: "Easy", source: "web")
    expect(tool.entries).to eq([ entry ])
  end

  it "changes only the note" do
    tool.call(entry_id: entry.id, note: "Hard")

    expect(entry.reload).to have_attributes(data: { "duration" => 30, "place" => "Park" },
      note: "Hard")
  end

  it "clears an optional value and the note when sent blank" do
    tool.call(entry_id: entry.id, data: { "place" => "" }, note: "")

    expect(entry.reload).to have_attributes(data: { "duration" => 30 }, note: nil)
  end

  it "returns the validation errors for the model to fix" do
    expect(tool.call(entry_id: entry.id, data: { "duration" => "" }))
      .to eq(error: "data.duration can't be blank")
    expect(entry.reload.data).to eq("duration" => 30, "place" => "Park")
    expect(tool.entries).to be_empty
  end

  it "refuses data that isn't an object" do
    expect(tool.call(entry_id: entry.id, data: '{"duration":45}'))
      .to eq(error: "data must be an object keyed by the tracker's field keys.")
  end

  it "refuses another user's entry" do
    other_tool = described_class.new(user: create(:user))

    expect(other_tool.call(entry_id: entry.id, data: { "duration" => 45 }))
      .to eq(error: "No entry has id #{entry.id}.")
    expect(entry.reload.data["duration"]).to eq(30)
  end
end
