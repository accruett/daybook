require "rails_helper"

RSpec.describe Mcp::ListTrackersTool, type: :request do
  include_context "MCP client"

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
