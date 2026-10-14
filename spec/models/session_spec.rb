require "rails_helper"

RSpec.describe Session, type: :model do
  let(:user) { create(:user) }

  describe "#mark_used" do
    it "moves updated_at to now when it's over a day old" do
      session = user.sessions.create!(updated_at: 2.days.ago)

      session.mark_used

      expect(session.reload.updated_at).to be_within(1.second).of(Time.current)
    end

    it "leaves updated_at alone when it's under a day old" do
      session = user.sessions.create!(updated_at: 2.hours.ago)

      expect { session.mark_used }.not_to change { session.reload.updated_at }
    end
  end
end
