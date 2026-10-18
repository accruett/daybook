require "rails_helper"

RSpec.describe Agents::DeleteEntryTool, type: :model do
  include ActiveSupport::Testing::TimeHelpers

  let(:user) { create(:user) }
  let(:tracker) do
    create(:tracker, name: "Workout", fields: [
      { key: "duration", label: "Duration", type: "duration", required: true }
    ])
  end
  let(:subscription) do
    create(:tracker_subscription, user:, tracker:, started_on: Date.new(2026, 10, 1))
  end
  let!(:entry) do
    create(:entry, tracker_subscription: subscription, logged_on: Date.new(2026, 10, 7),
      data: { duration: 30 })
  end
  let(:tool) { described_class.new(user:) }

  around { |example| travel_to(Time.zone.local(2026, 10, 8, 18)) { example.run } }

  it "deletes the entry and says what was deleted" do
    result = tool.call(entry_id: entry.id)

    expect(result)
      .to eq('Deleted Workout for 2026-10-07: {"data":{"duration":30},"note":null}')
    expect(Entry.exists?(entry.id)).to be(false)
    expect(tool.entries).to eq([ entry ])
  end

  it "returns the note so the entry can be logged again" do
    entry.update!(note: "Felt strong")

    expect(tool.call(entry_id: entry.id))
      .to eq('Deleted Workout for 2026-10-07: {"data":{"duration":30},"note":"Felt strong"}')
  end

  it "deletes an entry on a switched-off tracker" do
    subscription.update!(active: false)

    tool.call(entry_id: entry.id)

    expect(Entry.exists?(entry.id)).to be(false)
  end

  it "refuses another user's entry or an unknown id" do
    other_tool = described_class.new(user: create(:user))

    expect(other_tool.call(entry_id: entry.id)).to eq(error: "No entry has id #{entry.id}.")
    expect(tool.call(entry_id: 0)).to eq(error: "No entry has id 0.")
    expect(Entry.exists?(entry.id)).to be(true)
    expect(tool.entries).to be_empty
  end
end
