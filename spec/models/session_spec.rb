require "rails_helper"

# == Schema Information
#
# Table name: sessions
# Database name: primary
#
#  id         :bigint           not null, primary key
#  ip_address :string
#  user_agent :string
#  created_at :datetime         not null
#  updated_at :datetime         not null
#  user_id    :bigint           not null
#
# Indexes
#
#  index_sessions_on_user_id  (user_id)
#
# Foreign Keys
#
#  fk_rails_...  (user_id => users.id)
#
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

    it "marks the user active" do
      session = user.sessions.create!

      session.mark_used

      expect(user.reload.last_active_at).to be_within(1.second).of(Time.current)
    end
  end

  describe "#device_name" do
    it "names the browser and platform" do
      session = Session.new(user_agent: "Mozilla/5.0 (iPhone; CPU iPhone OS 18_0 like Mac OS X) " \
        "AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.0 Mobile/15E148 Safari/604.1")

      expect(session.device_name).to eq("Safari on iPhone")
    end

    it "falls back when there's no user agent" do
      expect(Session.new.device_name).to eq("Unknown browser")
    end
  end
end
