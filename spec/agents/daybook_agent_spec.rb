require "rails_helper"

RSpec.describe DaybookAgent, type: :model do
  let(:user) { create(:user) }
  let(:coding) { create(:tracker, name: "Coding") }
  let(:agent_request) { build(:agent_request, user:) }
  let(:chat) do
    described_class.chat(user:, agent_request:, provider: :anthropic, model: "claude-haiku-5-5",
      assume_model_exists: true)
  end

  before do
    create(:tracker_subscription, user:, tracker: coding)
    create(:tracker_subscription, :inactive, user:, tracker: create(:tracker, name: "Reading"))
  end

  it "tells the model today's date and the user's switched-on trackers" do
    instructions = chat.messages.first.content.to_s

    expect(instructions).to include(Date.current.iso8601, %("key":"#{coding.key}","name":"Coding"))
    expect(instructions).not_to include("Reading")
  end

  it "tells the model to put only what no field holds in the note" do
    expect(chat.messages.first.content.to_s)
      .to include("put only that part in the note, copied word for word",
        "never their whole message")
  end

  it "tells the model to fill text fields only with what the user said" do
    expect(chat.messages.first.content.to_s)
      .to include("with what the user said (no \"local shop\" when the user named no shop)")
  end

  it "tells the model to estimate optional fields the tracker says an AI can estimate" do
    expect(chat.messages.first.content.to_s)
      .to include("AI can estimate them: then estimate them from what the user said")
  end

  it "tells the model to ask which entry is meant instead of guessing" do
    expect(chat.messages.first.content.to_s)
      .to include("Change or delete an entry only when the message says which one")
  end

  it "tells the model to say what it can do when the message isn't about entries" do
    expect(chat.messages.first.content.to_s)
      .to include("If the message isn't about logging, changing or deleting entries")
  end

  it "gives the model its tools" do
    expect(chat.tools.values.map(&:name))
      .to eq([ "log_entry", "list_entries", "modify_entry", "delete_entry", "ask_user" ])
  end

  it "lets the model ask until a conversation's last follow-up" do
    first = create(:agent_request, user:, asked: true)
    follow_up = build(:agent_request, user:, conversation: first)

    expect(described_class.chat(user:, agent_request: follow_up, provider: :anthropic,
      model: "claude-haiku-5-5", assume_model_exists: true).tools[:ask_user]
      .call(question: "When?")).to be_a(String)

    AgentRequest::MAX_FOLLOW_UPS.times { create(:agent_request, user:, conversation: first) }

    expect(described_class.chat(user:, agent_request: follow_up, provider: :anthropic,
      model: "claude-haiku-5-5", assume_model_exists: true).tools[:ask_user]
      .call(question: "When?")).to include(:error)
  end

  it "uses each provider's model" do
    AgentRequest::PROVIDERS.each do |provider, settings|
      chat = described_class.chat(user:, agent_request:, provider: provider.to_sym,
        model: settings[:model], assume_model_exists: true)

      expect(chat.model.provider).to eq(provider)
      expect(chat.model.id).to eq(settings[:model])
      expect(chat.max_output_tokens).to eq(512)
    end
  end
end
