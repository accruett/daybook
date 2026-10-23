require "rails_helper"

RSpec.describe Admin::AgentRequests, type: :service do
  include ActiveSupport::Testing::TimeHelpers

  let(:user) { create(:user) }
  let(:today) { Date.new(2026, 10, 23) }

  around { |example| travel_to(Time.zone.local(2026, 10, 23, 15)) { example.run } }

  it "groups each conversation's follow-ups into one row, newest first" do
    older = create(:agent_request, user:, message: "deep work 2h", reply: "Logged.",
      input_tokens: 1000, output_tokens: 40, cost: 0.0001, created_at: 3.hours.ago)
    conversation = create(:agent_request, user:, message: "slept at 11:40",
      reply: "Wake time?", input_tokens: 2000, output_tokens: 50, cost: 0.0002,
      created_at: 1.hour.ago)
    create(:agent_request, user:, conversation:, message: "7:10", error: "RubyLLM::Error",
      cost: 0)
    create(:agent_request, user:, created_at: 1.day.ago)

    expect(described_class.call(from: today, to: today, provider: nil)).to eq(
      from: today,
      to: today,
      provider: nil,
      conversations: [
        { id: conversation.id, at: conversation.created_at, user:, provider: "anthropic",
          message: "slept at 11:40", reply: nil, turns: 2, input_tokens: 2000,
          output_tokens: 50, cost: 0.0002, failed: true },
        { id: older.id, at: older.created_at, user:, provider: "anthropic",
          message: "deep work 2h", reply: "Logged.", turns: 1, input_tokens: 1000,
          output_tokens: 40, cost: 0.0001, failed: false }
      ],
      totals: { conversations: 2, turns: 3, input_tokens: 3000, output_tokens: 90,
        cost: 0.0003 }
    )
  end

  it "keeps conversations in the date range and from the provider" do
    create(:agent_request, user:, created_at: 5.days.ago)
    kept = create(:agent_request, user:, provider: "gemini", created_at: 2.days.ago)
    create(:agent_request, user:, created_at: 2.days.ago)

    result = described_class.call(from: today - 3, to: today - 1, provider: "gemini")

    expect(result[:conversations].pluck(:id)).to eq([ kept.id ])
  end

  it "leaves the cost unknown when any turn's cost is unknown" do
    conversation = create(:agent_request, user:, cost: 0.0002)
    create(:agent_request, user:, conversation:, cost: nil)
    create(:agent_request, user:, cost: 0.0001)

    result = described_class.call(from: today, to: today, provider: nil)

    expect(result[:conversations].pluck(:cost)).to contain_exactly(nil, 0.0001)
    expect(result[:totals][:cost]).to be_nil
  end
end
