require "rails_helper"

RSpec.describe Reminders::Schedule, type: :model do
  let(:user) { create(:user) }

  it "groups the user's reminders by time, earliest first" do
    tracker = create(:tracker,
      reminders: [ { hour: 21, text: "Dinner?" }, { hour: 9, text: "B?" } ])
    income = create(:tracker, :finance, reminders: [ { hour: 21, wday: 1, text: "Income?" } ])
    create(:tracker_subscription, user:, tracker:)
    create(:tracker_subscription, user:, tracker: income)

    expect(described_class.call(user:)).to match([
      { time: "9am", reminders: [ include(tracker:, text: "B?", weekday: nil) ] },
      { time: "9pm", reminders: [ include(tracker:, text: "Dinner?", weekday: nil),
                                  include(tracker: income, text: "Income?", weekday: "Monday") ] }
    ])
  end

  it "leaves out trackers switched off" do
    tracker = create(:tracker, reminders: [ { hour: 9, text: "B?" } ])
    create(:tracker_subscription, :inactive, user:, tracker:)

    expect(described_class.call(user:)).to eq([])
  end
end
