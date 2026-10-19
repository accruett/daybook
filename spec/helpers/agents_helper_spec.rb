require "rails_helper"

RSpec.describe AgentsHelper, type: :helper do
  it "suggests up to three switched-on trackers' suggestions, in order" do
    user = create(:user)
    %w[ Read Coded Slept Ran ].each_with_index do |suggestion, position|
      create(:tracker_subscription, user:, tracker: create(:tracker, suggestion:, position:))
    end
    create(:tracker_subscription, user:, tracker: create(:tracker, suggestion: nil, position: -2))
    create(:tracker_subscription, user:, active: false,
      tracker: create(:tracker, suggestion: "Off", position: -1))

    expect(helper.agent_suggestions(user)).to eq(%w[ Read Coded Slept ])
  end
end
