require "rails_helper"

RSpec.describe DaybookAgent, type: :model do
  let(:user) { create(:user) }
  let(:coding) { create(:tracker, name: "Coding") }
  let(:agent_request) { build(:agent_request, user:) }
  let(:chat) do
    described_class.chat(user:, agent_request:, provider: :anthropic, model: "claude-haiku-4-5")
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

  it "tells the model to put what no field holds in the note, word for word" do
    expect(chat.messages.first.content.to_s)
      .to include("put it in the note, copied word for word")
  end

  it "tells the model to ask which entry is meant instead of guessing" do
    expect(chat.messages.first.content.to_s)
      .to include("Change or delete an entry only when the message says which one")
  end

  it "gives the model its tools" do
    expect(chat.tools.values.map(&:name))
      .to eq([ "log_entry", "list_entries", "modify_entry", "delete_entry", "ask_user" ])
  end

  it "uses each provider's model" do
    AgentRequest::PROVIDERS.each do |provider, settings|
      chat = described_class.chat(user:, agent_request:, provider: provider.to_sym,
        model: settings[:model])

      expect(chat.model.provider).to eq(provider)
    end
  end
end
