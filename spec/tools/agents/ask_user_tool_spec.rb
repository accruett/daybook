require "rails_helper"

RSpec.describe Agents::AskUserTool, type: :model do
  let(:tool) { described_class.new }

  it "has no question until the AI asks one" do
    expect(tool.question).to be_nil
  end

  it "keeps the question and tells the AI to end its reply with it" do
    result = tool.call(question: "What time did you wake up?")

    expect(result)
      .to eq("The user will answer in their next message. End your reply with this question.")
    expect(tool.question).to eq("What time did you wake up?")
  end

  it "refuses to ask on a conversation's last turn" do
    tool = described_class.new(last_turn: true)

    expect(tool.call(question: "What time did you wake up?")).to eq(error: "This chat can't " \
      "take another answer. Log what you can and tell the user what's still missing, so they " \
      "can send it in a new message.")
    expect(tool.question).to be_nil
  end
end
