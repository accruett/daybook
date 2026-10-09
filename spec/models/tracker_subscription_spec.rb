require "rails_helper"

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
end
