require "rails_helper"

RSpec.describe Sessions::Cleanup, type: :model do
  let(:user) { create(:user) }

  it "deletes sessions unused for 30 days and keeps the rest" do
    user.sessions.create!(updated_at: 31.days.ago)
    recent = user.sessions.create!(updated_at: 29.days.ago)

    described_class.call

    expect(Session.all).to eq([ recent ])
  end
end
