require "rails_helper"

RSpec.describe Agents::History, type: :service do
  include ActiveSupport::Testing::TimeHelpers

  let(:user) { create(:user, ai_provider: "anthropic") }

  around { |example| travel_to(Time.zone.local(2026, 10, 21, 13)) { example.run } }

  it "lists the last 30 days of chats by day, newest first" do
    old = create(:agent_request, user:, message: "deep work 2h", reply: "Logged Deep work.",
      created_at: 1.day.ago)
    today = create(:agent_request, user:, message: "slept at 11:40", reply: "Wake time?",
      asked: true, created_at: 2.hours.ago)
    answer = create(:agent_request, user:, conversation: today, message: "7:10",
      reply: "Logged Sleep.")
    create(:agent_request, user:, message: "too old", created_at: 31.days.ago)
    create(:agent_request, message: "not mine")
    entry = create(:entry, tracker_subscription: create(:tracker_subscription, user:),
      source: "agent", source_id: answer.id)

    expect(described_class.call(user)).to eq(days: [
      { date: Date.new(2026, 10, 21), chats: [
        { id: today.id, message: "slept at 11:40", reply: "Logged Sleep.",
          at: today.created_at, messages: 2, state: :done, entries: [ entry ] }
      ] },
      { date: Date.new(2026, 10, 20), chats: [
        { id: old.id, message: "deep work 2h", reply: "Logged Deep work.",
          at: old.created_at, messages: 1, state: :done, entries: [] }
      ] }
    ])
  end

  it "marks the open conversation waiting and older questions unanswered" do
    create(:agent_request, user:, asked: true, created_at: 1.day.ago)
    create(:agent_request, user:, error: "Faraday::TimeoutError", created_at: 3.hours.ago)
    create(:agent_request, user:, asked: true, created_at: 1.hour.ago)

    states = described_class.call(user)[:days].flat_map { |day| day[:chats] }.pluck(:state)

    expect(states).to eq(%i[ waiting failed unanswered ])
  end
end
