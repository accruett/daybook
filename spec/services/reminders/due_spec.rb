require "rails_helper"

RSpec.describe Reminders::Due, type: :model do
  include ActiveSupport::Testing::TimeHelpers

  let(:user) { create(:user) }
  let(:monday_evening) { Time.zone.local(2026, 11, 9, 21) }

  def subscribe(reminders, started_on: Date.current - 30, **attributes)
    tracker = create(:tracker, reminders:, **attributes)
    create(:tracker_subscription, user:, tracker:, started_on:)
  end

  around { |example| travel_to(monday_evening) { example.run } }

  it "lists reminders scheduled for this hour" do
    subscribe([ { hour: 21, text: "Did you read today?" } ], name: "Reading")
    subscribe([ { hour: 9, text: "How did you sleep?" } ], name: "Sleep")

    expect(described_class.call(user:))
      .to eq([ { name: "Reading", text: "Did you read today?", section: "habit" } ])
  end

  it "skips a tracker already logged today, but not one logged yesterday" do
    logged = subscribe([ { hour: 21, text: "Logged?" } ])
    yesterday = subscribe([ { hour: 21, text: "Not yet?" } ])
    create(:entry, tracker_subscription: logged, logged_on: Date.current, data: { duration: 20 })
    create(:entry, tracker_subscription: yesterday, logged_on: Date.yesterday,
      data: { duration: 20 })

    expect(described_class.call(user:).pluck(:text)).to eq([ "Not yet?" ])
  end

  it "skips a meal only when that meal is logged" do
    meals = subscribe(
      [ { hour: 21, text: "Dinner?", logged_with: { meal: "Dinner" } } ],
      fields: [ { key: "food", label: "Food", type: "text", required: true },
                { key: "meal", label: "Meal", type: "choice", options: %w[ Lunch Dinner ] } ]
    )
    create(:entry, tracker_subscription: meals, logged_on: Date.current,
      data: { food: "Dal", meal: "Lunch" })

    expect(described_class.call(user:).pluck(:text)).to eq([ "Dinner?" ])

    create(:entry, tracker_subscription: meals, logged_on: Date.current,
      data: { food: "Rice", meal: "Dinner" })

    expect(described_class.call(user:)).to be_empty
  end

  describe "a weekly reminder" do
    let!(:income) { subscribe([ { hour: 21, wday: 1, text: "Income?" } ], section: "finance",
      fields: [ { key: "amount", label: "Amount", type: "money", required: true } ]) }

    it "is due on its weekday" do
      expect(described_class.call(user:).pluck(:section)).to eq([ "finance" ])
    end

    it "isn't due on other days" do
      travel_to(monday_evening + 1.day)

      expect(described_class.call(user:)).to be_empty
    end

    it "is skipped when logged in the past week, but not before that" do
      create(:entry, tracker_subscription: income, logged_on: Date.current - 7,
        data: { amount: 100 })
      expect(described_class.call(user:)).not_to be_empty

      create(:entry, tracker_subscription: income, logged_on: Date.current - 6,
        data: { amount: 100 })
      expect(described_class.call(user:)).to be_empty
    end
  end

  it "skips trackers switched off" do
    subscribe([ { hour: 21, text: "Off" } ]).update!(active: false)

    expect(described_class.call(user:)).to be_empty
  end

  it "lists habits before finance" do
    subscribe([ { hour: 21, text: "Spent?" } ], section: "finance")
    subscribe([ { hour: 21, text: "Read?" } ])

    expect(described_class.call(user:).pluck(:text)).to eq(%w[ Read? Spent? ])
  end
end
