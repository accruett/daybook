require "rails_helper"

# == Schema Information
#
# Table name: tracker_subscriptions
# Database name: primary
#
#  id         :bigint           not null, primary key
#  active     :boolean          default(TRUE), not null
#  started_on :date             not null
#  created_at :datetime         not null
#  updated_at :datetime         not null
#  tracker_id :bigint           not null
#  user_id    :bigint           not null
#
# Indexes
#
#  index_tracker_subscriptions_on_tracker_id              (tracker_id)
#  index_tracker_subscriptions_on_user_id_and_tracker_id  (user_id,tracker_id) UNIQUE
#
# Foreign Keys
#
#  fk_rails_...  (tracker_id => trackers.id)
#  fk_rails_...  (user_id => users.id)
#
RSpec.describe TrackerSubscription, type: :model do
  subject { build(:tracker_subscription) }

  it { is_expected.to belong_to(:user) }
  it { is_expected.to belong_to(:tracker) }
  it { is_expected.to validate_presence_of(:started_on) }
  it { is_expected.to validate_uniqueness_of(:tracker_id).scoped_to(:user_id) }

  it "allows the user's own tracker" do
    user = create(:user)

    expect(build(:tracker_subscription, user: user, tracker: create(:tracker, user: user)))
      .to be_valid
  end

  it "rejects another user's tracker" do
    subscription = build(:tracker_subscription, tracker: create(:tracker, :custom))

    expect(subscription).not_to be_valid
    expect(subscription.errors).to include(:tracker)
  end

  it ".active returns only switched-on subscriptions" do
    active = create(:tracker_subscription)
    create(:tracker_subscription, :inactive)

    expect(described_class.active).to contain_exactly(active)
  end

  describe "#loggable_on?" do
    include ActiveSupport::Testing::TimeHelpers

    around { |example| travel_to(Time.zone.local(2026, 10, 8, 18)) { example.run } }

    let(:subscription) { build(:tracker_subscription, started_on: Date.new(2026, 10, 5)) }

    it "is true from the start date to today" do
      expect(subscription.loggable_on?(Date.new(2026, 10, 5))).to be(true)
      expect(subscription.loggable_on?(Date.new(2026, 10, 8))).to be(true)
    end

    it "is false before the start date, after today, or when switched off" do
      expect(subscription.loggable_on?(Date.new(2026, 10, 4))).to be(false)
      expect(subscription.loggable_on?(Date.new(2026, 10, 9))).to be(false)

      subscription.active = false
      expect(subscription.loggable_on?(Date.new(2026, 10, 8))).to be(false)
    end

    it "is true for any day up to today on a finance tracker" do
      subscription.tracker = build(:tracker, :finance)

      expect(subscription.loggable_on?(Date.new(2025, 1, 1))).to be(true)
      expect(subscription.loggable_on?(Date.new(2026, 10, 8))).to be(true)
      expect(subscription.loggable_on?(Date.new(2026, 10, 9))).to be(false)

      subscription.active = false
      expect(subscription.loggable_on?(Date.new(2026, 10, 8))).to be(false)
    end
  end
end
