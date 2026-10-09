require "rails_helper"

RSpec.describe Finance::Enable, type: :service do
  let(:user) { create(:user) }

  before { load Rails.root.join("db/seeds/trackers.rb") }

  it "switches on every finance tracker" do
    described_class.call(user: user)

    expect(user.tracker_subscriptions.active.map { |s| s.tracker.key })
      .to contain_exactly("income", "expense", "investment")
  end

  it "can be called again without duplicating subscriptions" do
    2.times { described_class.call(user: user) }

    expect(user.tracker_subscriptions.count).to eq(3)
  end

  it "switches finance trackers back on after they were turned off" do
    described_class.call(user: user)
    Finance::Disable.call(user: user)

    described_class.call(user: user)

    expect(user.tracker_subscriptions.active.count).to eq(3)
  end
end
