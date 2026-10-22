require "rails_helper"

RSpec.describe Mcp::DeleteEntryTool, type: :request do
  include_context "MCP client"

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
