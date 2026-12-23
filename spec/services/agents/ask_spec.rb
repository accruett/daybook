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
    allow(chat).to receive(:tokens).and_return(RubyLLM::Tokens.new(input: 1200, output: 80))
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
      agent_request: user.agent_requests.sole, provider: :gemini, model: "gemini-3.5-flash-lite",
      assume_model_exists: true)
    expect(chat).to have_received(:ask).with("coded for 90 minutes")
    expect(result).to eq(entries: user.entries.to_a, changed: [], deleted: [],
      reply: "Logged 1h 30m of Coding.", failed: false, conversation_id: nil)
    expect(user.agent_requests.sole).not_to be_asked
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
      reply: "Changed Coding to 45 minutes.", failed: false, conversation_id: nil)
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
      reply: "Deleted today's Coding.", failed: false, conversation_id: nil)
    expect(Entry.exists?(entry.id)).to be(false)
  end

  it "keeps the conversation and its usage" do
    described_class.call(user:, text: "coded for 90 minutes")

    request = user.agent_requests.sole
    expect(request).to have_attributes(provider: "gemini", model: "gemini-3.5-flash-lite",
      message: "coded for 90 minutes", reply: "Logged 1h 30m of Coding.", error: nil, credits: 1,
      input_tokens: 1200, output_tokens: 80, cost: BigDecimal("0.00056"))
    expect(request.transcript.pluck("role")).to eq(%w[ system user assistant tool assistant ])
    expect(request.transcript.third["tool_calls"]["call_1"]).to include("name" => "log_entry")
    expect(request.transcript.fourth).to include("tool_call_id" => "call_1",
      "content" => a_string_starting_with(
        %(Logged Coding for #{Date.current.iso8601}: {"duration":90})
      ))
    expect(request.transcript.last).to eq("role" => "assistant",
      "content" => "Logged 1h 30m of Coding.", "model" => "gemini-3.5-flash-lite",
      "input_tokens" => 700, "output_tokens" => 20,
      "thinking" => "The user coded for 90 minutes.", "finish_reason" => "stop")
  end

  it "prices the usage with Daybook's own rates, not ruby_llm's registry" do
    gemini = AgentRequest::PROVIDERS["gemini"].merge(
      pricing: { text_tokens: { standard: { input_per_million: 2, output_per_million: 10 } } }
    )
    stub_const("AgentRequest::PROVIDERS", AgentRequest::PROVIDERS.merge("gemini" => gemini))

    described_class.call(user:, text: "coded for 90 minutes")

    expect(user.agent_requests.sole.cost).to eq(BigDecimal("0.0032"))
  end

  it "prices cached input at the cache-read rate" do
    allow(chat).to receive(:tokens)
      .and_return(RubyLLM::Tokens.new(input: 200, output: 20, cache_read: 1000))

    described_class.call(user:, text: "coded for 90 minutes")

    expect(user.agent_requests.sole.cost).to eq(BigDecimal("0.00014"))
  end

  it "charges the credits of the user's chosen AI" do
    user.update!(ai_provider: "anthropic")

    described_class.call(user:, text: "coded for 90 minutes")

    expect(user.agent_requests.sole.credits).to eq(1)
  end

  it "keeps the error and reports the failure when the AI fails" do
    allow(chat).to receive(:ask) do |text|
      chat.add_message(role: :user, content: text)
      raise RubyLLM::OverloadedError
    end

    result = described_class.call(user:, text: "coded for 90 minutes")

    expect(result).to eq(entries: [], changed: [], deleted: [], reply: nil,
      failed: true, conversation_id: nil)
    request = user.agent_requests.sole
    expect(request.error).to start_with("RubyLLM::OverloadedError")
    expect(request.reply).to be_nil
    expect(request.credits).to eq(0)
    expect(request).to have_attributes(input_tokens: 1200, output_tokens: 80,
      cost: BigDecimal("0.00056"))
    expect(request.transcript.pluck("role")).to eq(%w[ system user ])
  end

  it "treats a timeout as a failure" do
    allow(chat).to receive(:ask).and_raise(Faraday::TimeoutError)

    result = described_class.call(user:, text: "coded for 90 minutes")

    expect(result).to eq(entries: [], changed: [], deleted: [], reply: nil,
      failed: true, conversation_id: nil)
    expect(user.agent_requests.sole.error).to start_with("Faraday::TimeoutError")
  end

  it "returns what was logged before the AI failed" do
    allow(chat).to receive(:ask) do
      chat.tools[:log_entry].call(**tool_call.arguments.symbolize_keys)
      raise RubyLLM::OverloadedError
    end

    result = described_class.call(user:, text: "coded for 90 minutes")

    expect(result).to eq(entries: user.entries.to_a, changed: [], deleted: [], reply: nil,
      failed: true, conversation_id: nil)
    expect(result[:entries].size).to eq(1)
  end

  it "returns only the entries it logged" do
    allow(chat).to receive(:ask) do
      create(:entry, tracker_subscription: user.tracker_subscriptions.sole)
      chat.add_message(role: :assistant, content: "Nothing to log.")
    end

    result = described_class.call(user:, text: "watered the plants")

    expect(result).to eq(entries: [], changed: [], deleted: [], reply: "Nothing to log.",
      failed: false, conversation_id: nil)
  end

  it "keeps the conversation going when the AI asks for a missing value" do
    allow(chat).to receive(:ask) do
      chat.tools[:log_entry].call(**tool_call.arguments.symbolize_keys)
      chat.tools[:ask_user].call(question: "What time did you wake up?")
      chat.add_message(role: :assistant, content: "Logged Coding. What time did you wake up?")
    end

    result = described_class.call(user:, text: "coded for 90 minutes, slept at 10pm")

    request = user.agent_requests.sole
    expect(result).to eq(entries: user.entries.to_a, changed: [], deleted: [],
      reply: "Logged Coding. What time did you wake up?", failed: false,
      conversation_id: request.id)
    expect(request.conversation).to be_nil
    expect(request).to be_asked
  end

  context "when the AI keeps calling tools" do
    def call_tools(count)
      count.times { chat.send(:execute_tool_with_callbacks, tool_call) }
      chat.add_message(role: :assistant, content: "Logged Coding.")
    end

    it "lets it make #{AgentRequest::MAX_TOOL_CALLS} tool calls" do
      allow(chat).to receive(:ask) { call_tools(AgentRequest::MAX_TOOL_CALLS) }

      result = described_class.call(user:, text: "coded for 90 minutes")

      expect(result).to include(reply: "Logged Coding.", failed: false)
      expect(user.entries.count).to eq(AgentRequest::MAX_TOOL_CALLS)
    end

    it "stops it before the next one, keeping what it did and the credit" do
      allow(chat).to receive(:ask) { call_tools(AgentRequest::MAX_TOOL_CALLS + 1) }

      result = described_class.call(user:, text: "coded for 90 minutes")

      reply = "I've hit the limit of 10 actions for one message. " \
        "Please send the rest as a new message."
      expect(result).to eq(entries: user.entries.to_a, changed: [], deleted: [], reply:,
        failed: false, conversation_id: nil)
      expect(user.entries.count).to eq(AgentRequest::MAX_TOOL_CALLS)
      expect(user.agent_requests.sole).to have_attributes(reply:, error: nil, credits: 1,
        input_tokens: 1200, output_tokens: 80)
    end

    it "leaves no conversation open when it asked before being stopped" do
      allow(chat).to receive(:ask) do
        chat.tools[:ask_user].call(question: "What time did you wake up?")
        call_tools(AgentRequest::MAX_TOOL_CALLS + 1)
      end

      result = described_class.call(user:, text: "slept at 10pm")

      expect(result[:conversation_id]).to be_nil
      expect(user.agent_requests.sole).not_to be_asked
      expect(user.open_agent_conversation).to be_nil
    end
  end

  context "with a conversation" do
    let!(:first) do
      create(:agent_request, user:, message: "slept at 10pm", reply: "What time did you wake up?",
        asked: true)
    end

    it "replays its earlier turns before the new message" do
      create(:agent_request, user:, conversation: first, message: "6", error: "Faraday::TimeoutError")
      create(:agent_request, user:, conversation: first, message: "6 something",
        reply: "Which 6, morning or evening?", asked: true)

      result = described_class.call(user:, text: "6:30 am", conversation_id: first.id.to_s)

      expect(chat.messages.drop(1).first(5).map { |message| [ message.role, message.content ] })
        .to eq([
          [ :user, "slept at 10pm" ], [ :assistant, "What time did you wake up?" ],
          [ :user, "6 something" ], [ :assistant, "Which 6, morning or evening?" ],
          [ :user, "6:30 am" ]
        ])
      expect(user.agent_requests.last).to have_attributes(message: "6:30 am", conversation: first,
        credits: 0)
      expect(result[:conversation_id]).to be_nil
    end

    it "points every follow-up at the first request" do
      create(:agent_request, user:, conversation: first, message: "6", reply: "Morning?",
        asked: true)
      allow(chat).to receive(:ask) do
        chat.tools[:ask_user].call(question: "Morning or evening?")
        chat.add_message(role: :assistant, content: "Morning or evening?")
      end

      result = described_class.call(user:, text: "6 something", conversation_id: first.id)

      expect(result[:conversation_id]).to eq(first.id)
      expect(user.agent_requests.last.conversation).to eq(first)
    end

    it "keeps the conversation when the AI fails, so a retry continues it" do
      allow(chat).to receive(:ask).and_raise(RubyLLM::OverloadedError)

      result = described_class.call(user:, text: "6:30 am", conversation_id: first.id)

      expect(result).to include(failed: true, conversation_id: first.id)
    end

    it "starts a new, paid conversation for another user's conversation" do
      other = create(:user, ai_provider: "gemini")

      described_class.call(user: other, text: "coded for 90 minutes", conversation_id: first.id)

      expect(other.agent_requests.sole).to have_attributes(conversation: nil, credits: 1)
    end

    it "starts a new, paid conversation for one that isn't open" do
      create(:agent_request, user:)

      described_class.call(user:, text: "coded for 90 minutes", conversation_id: first.id)

      expect(user.agent_requests.last).to have_attributes(conversation: nil, credits: 1)
    end

    it "doesn't let the AI ask on the last follow-up, so the conversation ends" do
      (AgentRequest::MAX_FOLLOW_UPS - 1).times do
        create(:agent_request, user:, conversation: first, asked: true)
      end
      allow(DaybookAgent).to receive(:chat).and_wrap_original do |original, **args|
        original.call(**args).tap do |chat|
          allow(chat).to receive(:ask) do
            chat.tools[:ask_user].call(question: "Morning or evening?")
            chat.add_message(role: :assistant, content: "Send it again with morning or evening.")
          end
        end
      end

      result = described_class.call(user:, text: "6 something", conversation_id: first.id)

      expect(user.agent_requests.last)
        .to have_attributes(conversation: first, credits: 0, asked: false)
      expect(result[:conversation_id]).to be_nil
    end

    it "continues after a failed follow-up that would have filled the cap" do
      (AgentRequest::MAX_FOLLOW_UPS - 1).times do
        create(:agent_request, user:, conversation: first, asked: true)
      end
      create(:agent_request, user:, conversation: first, error: "Faraday::TimeoutError")

      described_class.call(user:, text: "6:30 am", conversation_id: first.id)

      expect(user.agent_requests.last).to have_attributes(conversation: first, credits: 0)
    end
  end

  context "when the credits run out" do
    around { |example| travel_to(Time.zone.local(2026, 10, 21, 10)) { example.run } }

    before { user.update!(created_at: Time.zone.local(2026, 3, 15, 9)) }

    it "allows a message that uses the last of today's credits" do
      create(:agent_request, user:, credits: 9)

      described_class.call(user:, text: "coded for 90 minutes")

      expect(chat).to have_received(:ask)
    end

    it "refuses without asking the AI once today's credits are used" do
      create(:agent_request, user:, credits: 10)

      result = described_class.call(user:, text: "coded for 90 minutes")

      expect(result).to eq(entries: [], changed: [], deleted: [],
        reply: "You've used today's credits. They're back tomorrow.",
        failed: false, conversation_id: nil)
      expect(DaybookAgent).not_to have_received(:chat)
      expect(user.agent_requests.count).to eq(1)
    end

    it "refuses once this month's credits are used" do
      create(:agent_request, user:, credits: 200, created_at: Time.zone.local(2026, 10, 16))

      result = described_class.call(user:, text: "coded for 90 minutes")

      expect(result[:reply])
        .to eq("You've used this month's credits. They're back on Sunday 15 Nov.")
      expect(DaybookAgent).not_to have_received(:chat)
    end

    it "still answers a question it asked, since follow-ups are free" do
      first = create(:agent_request, user:, credits: 10, message: "slept at 10pm",
        reply: "What time did you wake up?", asked: true)

      described_class.call(user:, text: "6:30 am", conversation_id: first.id)

      expect(chat).to have_received(:ask).with("6:30 am")
    end

    it "holds a no-email account to today's credits from the day it signs up" do
      user = create(:user, :no_email, ai_provider: "gemini")
      create(:agent_request, user:, credits: 10)

      result = described_class.call(user:, text: "coded for 90 minutes")

      expect(result[:reply]).to eq("You've used today's credits. They're back tomorrow.")
      expect(DaybookAgent).not_to have_received(:chat)
    end
  end

  it "refuses a blank message without asking the AI" do
    result = described_class.call(user:, text: "  \n ")

    expect(result).to eq(entries: [], changed: [], deleted: [],
      reply: "Type what should be logged.", failed: false, conversation_id: nil)
    expect(DaybookAgent).not_to have_received(:chat)
    expect(user.agent_requests).to be_empty
  end
end
