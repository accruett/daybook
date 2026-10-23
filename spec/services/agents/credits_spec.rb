require "rails_helper"

RSpec.describe Agents::Credits, type: :service do
  include ActiveSupport::Testing::TimeHelpers

  let(:user) { create(:user, created_at: Time.zone.local(2026, 3, 15, 9)) }

  around { |example| travel_to(Time.zone.local(2026, 10, 21, 10)) { example.run } }

  it "counts the credits left since the signup anniversary and today" do
    create(:agent_request, user:, credits: 3, created_at: Time.zone.local(2026, 10, 21, 8))
    create(:agent_request, user:, credits: 1, created_at: Time.zone.local(2026, 10, 21, 9))
    create(:agent_request, user:, credits: 10, created_at: Time.zone.local(2026, 10, 15, 0, 5))

    expect(described_class.call(user))
      .to eq(month_left: 186, today_left: 6, month_resets_on: Date.new(2026, 11, 15))
  end

  it "ignores requests before the anniversary and other users' requests" do
    create(:agent_request, user:, credits: 50, created_at: Time.zone.local(2026, 10, 14, 23))
    create(:agent_request, credits: 5)

    expect(described_class.call(user)).to include(month_left: 200, today_left: 10)
  end
end
