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
  end
end
