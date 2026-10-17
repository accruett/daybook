require "rails_helper"

RSpec.describe Agents::Cleanup, type: :service do
  def conversation
    { message: "coded 2h", reply: "Logged Coding.", transcript: [ { role: "user" } ],
      error: "RubyLLM::OverloadedError", input_tokens: 1200, output_tokens: 80, cost: 0.0004 }
  end

  it "clears conversations older than 30 days and keeps their usage" do
    old = create(:agent_request, **conversation, created_at: 31.days.ago)
    recent = create(:agent_request, **conversation, created_at: 29.days.ago)

    described_class.call

    expect(old.reload).to have_attributes(message: nil, reply: nil, transcript: nil, error: nil,
      input_tokens: 1200, output_tokens: 80, cost: BigDecimal("0.0004"))
    expect(recent.reload).to have_attributes(message: "coded 2h", reply: "Logged Coding.")
  end
end
