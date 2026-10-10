require "rails_helper"

RSpec.describe "Tracker subscriptions", type: :request do
  let(:user) { create(:user) }
  let(:tracker) { create(:tracker) }

  before { sign_in(user) }

  it "switches a tracker on" do
    post tracker_subscription_path(tracker)

    expect(response).to redirect_to(trackers_path)
    expect(user.tracker_subscriptions.active.pluck(:tracker_id)).to eq([ tracker.id ])
  end

  it "shows a notice when switched on" do
    post tracker_subscription_path(tracker)
    follow_redirect!

    assert_select "#flash .toast[role=status]", text: "#{tracker.name} is on."
  end

  it "switches a tracker off" do
    subscription = create(:tracker_subscription, user: user, tracker: tracker)

    delete tracker_subscription_path(tracker)

    expect(response).to redirect_to(trackers_path)
    expect(subscription.reload.active).to be(false)
  end

  it "shows a notice when switched off" do
    create(:tracker_subscription, user: user, tracker: tracker)

    delete tracker_subscription_path(tracker)
    follow_redirect!

    assert_select "#flash .toast[role=status]",
      text: "#{tracker.name} is off. Your entries are kept."
  end

  it "returns 404 for a finance tracker" do
    post tracker_subscription_path(create(:tracker, :finance))

    expect(response).to have_http_status(:not_found)
    expect(TrackerSubscription.count).to eq(0)
  end

  it "returns 404 for another user's tracker" do
    other = create(:tracker, :custom)

    post tracker_subscription_path(other)

    expect(response).to have_http_status(:not_found)
    expect(TrackerSubscription.count).to eq(0)
  end
end
