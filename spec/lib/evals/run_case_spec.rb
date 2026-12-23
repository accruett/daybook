require "rails_helper"

RSpec.describe Evals::RunCase, type: :service do
  let(:yesterday) { Date.yesterday.iso8601 }
  let(:run) do
    { "tracker" => "workout", "logged_on" => yesterday, "data" => { "duration" => 45 } }
  end
  let(:eval_case) { { id: "gym", say: "Did 30 min too", before: [ run ], after: [] } }

  before { create(:tracker, key: "workout") }

  def fake_agent(&answer)
    allow(DaybookAgent).to receive(:chat).and_wrap_original do |original, **args|
      original.call(**args).tap do |chat|
        allow(chat).to receive(:tokens)
          .and_return(RubyLLM::Tokens.new(input: 1_000_000, output: 0))
        allow(chat).to receive(:ask) { answer.call(chat) }
      end
    end
  end

  it "returns the entries the user ends up with and what the request used" do
    fake_agent do |chat|
      chat.tools[:log_entry].call(tracker_key: "workout", data: { "duration" => 30 },
        logged_on: yesterday)
      chat.add_message(role: :assistant, content: "Logged it.")
    end

    result = described_class.call(eval_case:, provider: "anthropic")

    expect(result).to include(
      entries: [
        run.merge("note" => nil),
        run.merge("data" => { "duration" => 30 }, "note" => nil)
      ],
      asked: false, error: nil, reply: "Logged it.", input_tokens: 1_000_000, output_tokens: 0,
      cost: 0.1
    )
    expect(result[:transcript].last).to include("content" => "Logged it.")
    expect(result[:seconds]).to be >= 0
  end

  it "says when the agent asked a question" do
    fake_agent do |chat|
      chat.tools[:ask_user].call(question: "How long?")
      chat.add_message(role: :assistant, content: "How long?")
    end

    expect(described_class.call(eval_case:, provider: "anthropic")).to include(asked: true)
  end

  it "returns the error when the AI fails" do
    fake_agent { raise RubyLLM::Error, "overloaded" }

    expect(described_class.call(eval_case:, provider: "anthropic"))
      .to include(error: "RubyLLM::Error: overloaded", reply: nil)
  end

  it "leaves nothing in the database" do
    fake_agent { |chat| chat.add_message(role: :assistant, content: "Done.") }

    described_class.call(eval_case:, provider: "anthropic")

    expect([ User.count, Entry.count, AgentRequest.count ]).to eq([ 0, 0, 0 ])
  end
end
