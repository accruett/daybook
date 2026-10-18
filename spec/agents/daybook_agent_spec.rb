require "rails_helper"

RSpec.describe DaybookAgent, type: :model do
  let(:user) { create(:user) }
  let(:coding) { create(:tracker, name: "Coding") }
  let(:chat) { described_class.chat(user:, provider: :anthropic, model: "claude-haiku-4-5") }

  before do
    create(:tracker_subscription, user:, tracker: coding)
    create(:tracker_subscription, :inactive, user:, tracker: create(:tracker, name: "Reading"))
  end

  it "tells the model today's date and the user's switched-on trackers" do
    instructions = chat.messages.first.content.to_s

    expect(instructions).to include(Date.current.iso8601, %("key":"#{coding.key}","name":"Coding"))
    expect(instructions).not_to include("Reading")
  end

  it "gives the model its tools" do
    expect(chat.tools.values.map(&:name))
      .to eq([ "log_entry", "list_entries", "modify_entry", "delete_entry" ])
  end

  it "uses each provider's model" do
    AgentRequest::PROVIDERS.each do |provider, settings|
      chat = described_class.chat(user:, provider: provider.to_sym, model: settings[:model])

      expect(chat.model.provider).to eq(provider)
    end
  end
end
