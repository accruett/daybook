require "rails_helper"

RSpec.describe Finance::Disable, type: :service do
  let(:user) { create(:user) }

  it "switches finance trackers off and keeps habits and the rows" do
    finance = create(:tracker_subscription, user: user, tracker: create(:tracker, :finance))
    habit = create(:tracker_subscription, user: user, tracker: create(:tracker))

    described_class.call(user: user)

    expect(finance.reload).not_to be_active
    expect(habit.reload).to be_active
  end

  it "skips finance trackers the user never switched on" do
    create(:tracker, :finance)

    expect { described_class.call(user: user) }.not_to change(TrackerSubscription, :count)
  end
end
