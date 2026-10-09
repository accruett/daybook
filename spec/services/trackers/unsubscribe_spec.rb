require "rails_helper"

RSpec.describe Trackers::Unsubscribe, type: :service do
  let(:user) { create(:user) }
  let(:tracker) { create(:tracker) }

  it "switches the tracker off without deleting the subscription" do
    subscription = create(:tracker_subscription, user: user, tracker: tracker)

    expect { described_class.call(user: user, tracker: tracker) }
      .not_to change(TrackerSubscription, :count)
    expect(subscription.reload.active).to be(false)
  end

  it "returns nil when the tracker was never switched on" do
    expect(described_class.call(user: user, tracker: tracker)).to be_nil
  end
end
