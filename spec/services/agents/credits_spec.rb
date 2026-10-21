require "rails_helper"

RSpec.describe Agents::Credits, type: :service do
  include ActiveSupport::Testing::TimeHelpers

  let(:user) { create(:user) }

  around { |example| travel_to(Time.zone.local(2026, 10, 21, 10)) { example.run } }

  it "counts the credits left this month and today" do
    create(:agent_request, user:, credits: 3, created_at: Time.zone.local(2026, 10, 21, 8))
    create(:agent_request, user:, credits: 1, created_at: Time.zone.local(2026, 10, 21, 9))
    create(:agent_request, user:, credits: 10, created_at: Time.zone.local(2026, 10, 5, 9))

    expect(described_class.call(user)).to eq(month_left: 86, today_left: 21)
  end

  it "ignores last month's requests and other users' requests" do
    create(:agent_request, user:, credits: 50, created_at: Time.zone.local(2026, 9, 30, 23))
    create(:agent_request, credits: 5)

    expect(described_class.call(user)).to eq(month_left: 100, today_left: 25)
  end
end
