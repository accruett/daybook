require 'rails_helper'

# == Schema Information
#
# Table name: announcements
# Database name: primary
#
#  id         :bigint           not null, primary key
#  body       :text             not null
#  ends_at    :datetime         not null
#  starts_at  :datetime         not null
#  title      :string           not null
#  created_at :datetime         not null
#  updated_at :datetime         not null
#
# Indexes
#
#  index_announcements_on_starts_at_and_ends_at  (starts_at,ends_at)
#
RSpec.describe Announcement, type: :model do
  it { is_expected.to validate_presence_of(:title) }
  it { is_expected.to validate_length_of(:title).is_at_most(100) }
  it { is_expected.to validate_presence_of(:body) }
  it { is_expected.to validate_presence_of(:starts_at) }
  it { is_expected.to validate_presence_of(:ends_at) }

  it "needs ends_at after starts_at" do
    announcement = build(:announcement, starts_at: 1.hour.ago, ends_at: 2.hours.ago)

    expect(announcement).not_to be_valid
    expect(announcement.errors[:ends_at]).to be_present
  end

  describe ".live" do
    it "returns only announcements that have started and not yet ended" do
      live = create(:announcement)
      create(:announcement, starts_at: 2.days.ago, ends_at: 1.day.ago)
      create(:announcement, starts_at: 1.day.from_now, ends_at: 2.days.from_now)

      expect(Announcement.live).to eq([ live ])
    end
  end
end
