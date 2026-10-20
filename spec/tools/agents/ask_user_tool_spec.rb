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
end
