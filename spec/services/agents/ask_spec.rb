require "rails_helper"

RSpec.describe Agents::Ask, type: :service do
  include ActiveSupport::Testing::TimeHelpers

  let(:user) { create(:user, ai_provider: "gemini") }
  let(:tracker) { create(:tracker, name: "Coding") }
  let(:chat) do
    DaybookAgent.chat(user:, agent_request: build(:agent_request, user:), provider: :gemini,
      model: "gemini-3.5-flash-lite")
  end
  let(:tool_call) do
    RubyLLM::ToolCall.new(id: "call_1", name: "log_entry",
      arguments: { "tracker_key" => tracker.key, "data" => { "duration" => 90 } })
  end

  before do
    create(:tracker_subscription, user:, tracker:)
    allow(DaybookAgent).to receive(:chat).and_return(chat)
    allow(chat).to receive_messages(tokens: RubyLLM::Tokens.new(input: 1200, output: 80),
      cost: RubyLLM::Cost.new(total: 0.0004))
    allow(chat).to receive(:ask) do |text|
      chat.add_message(role: :user, content: text)
      chat.add_message(role: :assistant, content: "", tool_calls: { "call_1" => tool_call })
      result = chat.tools[:log_entry].call(**tool_call.arguments.symbolize_keys)
      chat.add_message(role: :tool, content: result, tool_call_id: "call_1")
      chat.add_message(role: :assistant, content: "Logged 1h 30m of Coding.",
        model: "gemini-3.5-flash-lite", input_tokens: 700, output_tokens: 20,
        thinking: "The user coded for 90 minutes.", finish_reason: "stop")
    end
  end

  it "asks the user's chosen AI and returns the entries it logged" do
    result = described_class.call(user:, text: "coded for 90 minutes")

    expect(DaybookAgent).to have_received(:chat).with(user:,
      agent_request: user.agent_requests.sole, provider: :gemini, model: "gemini-3.5-flash-lite")
    expect(chat).to have_received(:ask).with("coded for 90 minutes")
    expect(result).to eq(entries: user.entries.to_a, changed: [], deleted: [],
      reply: "Logged 1h 30m of Coding.", failed: false)
    expect(result[:entries].sole.source).to eq("agent")
  end

  it "links the entries it logs to the request" do
    allow(DaybookAgent).to receive(:chat).and_wrap_original do |original, **args|
      original.call(**args).tap do |chat|
        allow(chat).to receive(:ask) do
          chat.tools[:log_entry].call(**tool_call.arguments.symbolize_keys)
          chat.add_message(role: :assistant, content: "Logged Coding.")
        end
      end
    end

    described_class.call(user:, text: "coded for 90 minutes")

    expect(user.agent_requests.sole.entries).to eq(user.entries.to_a)
  end

  it "returns the entries it changed" do
    entry = create(:entry, tracker_subscription: user.tracker_subscriptions.sole,
      data: { duration: 30 })
    allow(chat).to receive(:ask) do
      chat.tools[:modify_entry].call(entry_id: entry.id, data: { "duration" => 45 })
      chat.add_message(role: :assistant, content: "Changed Coding to 45 minutes.")
    end

    result = described_class.call(user:, text: "make today's coding 45 minutes")

    expect(result).to eq(entries: [], changed: [ entry ], deleted: [],
      reply: "Changed Coding to 45 minutes.", failed: false)
    expect(entry.reload.data).to eq("duration" => 45)
  end

  it "returns the entries it deleted" do
    entry = create(:entry, tracker_subscription: user.tracker_subscriptions.sole)
    allow(chat).to receive(:ask) do
      chat.tools[:delete_entry].call(entry_id: entry.id)
      chat.add_message(role: :assistant, content: "Deleted today's Coding.")
    end

    result = described_class.call(user:, text: "delete today's coding")

    expect(result).to eq(entries: [], changed: [], deleted: [ entry ],
      reply: "Deleted today's Coding.", failed: false)
    expect(Entry.exists?(entry.id)).to be(false)
  end

  it "keeps the conversation and its usage" do
    described_class.call(user:, text: "coded for 90 minutes")

    request = user.agent_requests.sole
    expect(request).to have_attributes(provider: "gemini", model: "gemini-3.5-flash-lite",
      message: "coded for 90 minutes", reply: "Logged 1h 30m of Coding.", error: nil,
      input_tokens: 1200, output_tokens: 80, cost: BigDecimal("0.0004"))
    expect(request.transcript.pluck("role")).to eq(%w[ system user assistant tool assistant ])
    expect(request.transcript.third["tool_calls"]["call_1"]).to include("name" => "log_entry")
    expect(request.transcript.fourth).to include("tool_call_id" => "call_1",
      "content" => %(Logged Coding for #{Date.current.iso8601}: {"duration":90}))
    expect(request.transcript.last).to eq("role" => "assistant",
      "content" => "Logged 1h 30m of Coding.", "model" => "gemini-3.5-flash-lite",
      "input_tokens" => 700, "output_tokens" => 20,
      "thinking" => "The user coded for 90 minutes.", "finish_reason" => "stop")
  end

  it "keeps the error and reports the failure when the AI fails" do
    allow(chat).to receive(:ask) do |text|
      chat.add_message(role: :user, content: text)
      raise RubyLLM::OverloadedError
    end

    result = described_class.call(user:, text: "coded for 90 minutes")

    expect(result).to eq(entries: [], changed: [], deleted: [], reply: nil, failed: true)
    request = user.agent_requests.sole
    expect(request.error).to start_with("RubyLLM::OverloadedError")
    expect(request.reply).to be_nil
    expect(request.transcript.pluck("role")).to eq(%w[ system user ])
  end

  it "treats a timeout as a failure" do
    allow(chat).to receive(:ask).and_raise(Faraday::TimeoutError)

    result = described_class.call(user:, text: "coded for 90 minutes")

    expect(result).to eq(entries: [], changed: [], deleted: [], reply: nil, failed: true)
    expect(user.agent_requests.sole.error).to start_with("Faraday::TimeoutError")
  end

  it "returns what was logged before the AI failed" do
    allow(chat).to receive(:ask) do
      chat.tools[:log_entry].call(**tool_call.arguments.symbolize_keys)
      raise RubyLLM::OverloadedError
    end

    result = described_class.call(user:, text: "coded for 90 minutes")

    expect(result).to eq(entries: user.entries.to_a, changed: [], deleted: [], reply: nil,
      failed: true)
    expect(result[:entries].size).to eq(1)
  end

  it "returns only the entries it logged" do
    allow(chat).to receive(:ask) do
      create(:entry, tracker_subscription: user.tracker_subscriptions.sole)
      chat.add_message(role: :assistant, content: "Nothing to log.")
    end

    result = described_class.call(user:, text: "watered the plants")

    expect(result).to eq(entries: [], changed: [], deleted: [], reply: "Nothing to log.",
      failed: false)
  end

  it "refuses a blank message without asking the AI" do
    result = described_class.call(user:, text: "  \n ")

    expect(result).to eq(entries: [], changed: [], deleted: [],
      reply: "Type what should be logged.", failed: false)
    expect(DaybookAgent).not_to have_received(:chat)
    expect(user.agent_requests).to be_empty
  end

  it "refuses without asking the AI once the daily limit is used" do
    create_list(:agent_request, 2, user:)

    result = described_class.call(user:, text: "coded for 90 minutes")

    expect(result).to eq(entries: [], changed: [], deleted: [],
      reply: "You've used today's 2 requests. Try again tomorrow.",
      failed: false)
    expect(DaybookAgent).not_to have_received(:chat)
    expect(user.agent_requests.count).to eq(2)
  end

  it "refuses without asking the AI until a no-email account's wait is over" do
    travel_to Time.zone.local(2026, 10, 19, 10, 0) do
      no_email_user = create(:user, :no_email, ai_provider: "gemini")

      result = described_class.call(user: no_email_user, text: "coded for 90 minutes")

      expect(result).to eq(entries: [], changed: [], deleted: [],
        reply: "Tell Daybook unlocks on Monday 26 Oct.", failed: false)
      expect(DaybookAgent).not_to have_received(:chat)
      expect(no_email_user.agent_requests).to be_empty
    end
  end
end
