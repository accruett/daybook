require "rails_helper"

RSpec.describe Habits::WeekReport, type: :service do
  include ActiveSupport::Testing::TimeHelpers

  let(:user) { create(:user) }
  let(:days) { Date.new(2026, 10, 5).all_week.to_a }
  let(:sleep_tracker) do
    create(:tracker, key: "sleep", name: "Sleep", fields: [
      { key: "slept_at", label: "Went to bed", type: "datetime", required: true },
      { key: "woke_at", label: "Woke up", type: "datetime", required: true },
      { key: "quality", label: "Sleep quality", type: "choice",
        options: %w[ Poor Okay Good Great ] }
    ])
  end
  let(:meals_tracker) do
    create(:tracker, key: "meals", name: "Meals", color: "orange", fields: [
      { key: "food", label: "What you ate", type: "text", required: true },
      { key: "protein", label: "Protein (g)", type: "number" },
      { key: "calories", label: "Calories", type: "number" }
    ])
  end

  around { |example| travel_to(Time.zone.local(2026, 10, 11, 18)) { example.run } }

  def subscribe(tracker, **attributes)
    create(:tracker_subscription, user:, tracker:, started_on: Date.new(2026, 9, 1), **attributes)
  end

  def log_sleep(subscription, on, minutes, quality = nil)
    woke_at = Time.zone.local(on.year, on.month, on.day, 7)
    data = { slept_at: (woke_at - minutes.minutes).iso8601, woke_at: woke_at.iso8601,
             quality: quality }.compact
    create(:entry, tracker_subscription: subscription, logged_on: on, data:)
  end

  def log_meal(subscription, on, calories: nil, protein: nil)
    create(:entry, tracker_subscription: subscription, logged_on: on,
      data: { food: "Rice and dal", calories:, protein: }.compact)
  end

  def report
    described_class.call(user:, days:)
  end

  it "averages sleep and quality over the nights logged" do
    subscription = subscribe(sleep_tracker)
    log_sleep(subscription, days[0], 420, "Good")
    log_sleep(subscription, days[1], 360, "Okay")
    log_sleep(subscription, days[2], 480, "Great")

    expect(report[:sleep]).to eq(
      tracker: sleep_tracker, nights: 3, minutes: 420, quality: "Good", quality_score: 3.0,
      minutes_change: nil
    )
  end

  it "leaves quality out when no night has one" do
    log_sleep(subscribe(sleep_tracker), days[0], 420)

    expect(report[:sleep].values_at(:quality, :quality_score)).to eq([ nil, nil ])
  end

  it "adds up a day's sleep before averaging over the nights" do
    subscription = subscribe(sleep_tracker)
    log_sleep(subscription, days[0], 360)
    log_sleep(subscription, days[0], 60)
    log_sleep(subscription, days[1], 420)

    expect(report[:sleep].values_at(:nights, :minutes)).to eq([ 2, 420 ])
  end

  it "skips sleep that ends before it starts" do
    subscription = subscribe(sleep_tracker)
    log_sleep(subscription, days[0], 420)
    log_sleep(subscription, days[1], -60)

    expect(report[:sleep][:minutes]).to eq(420)
  end

  it "skips a quality it doesn't know" do
    subscription = subscribe(sleep_tracker)
    log_sleep(subscription, days[0], 420, "Great")
    log_sleep(subscription, days[1], 420, "Good").update_column(:data,
      { slept_at: "2026-10-06T00:00:00+05:30", woke_at: "2026-10-06T07:00:00+05:30",
        quality: "Excellent" })

    expect(report[:sleep].values_at(:quality, :quality_score)).to eq([ "Great", 4.0 ])
  end

  it "compares sleep with the week before" do
    subscription = subscribe(sleep_tracker)
    log_sleep(subscription, days[0], 420)
    log_sleep(subscription, days[0] - 7, 400)

    expect(report[:sleep][:minutes_change]).to eq(20)
  end

  it "averages each day's meals over the days with an estimate" do
    subscription = subscribe(meals_tracker)
    log_meal(subscription, days[0], calories: 600, protein: 20)
    log_meal(subscription, days[0], calories: 900, protein: 30)
    log_meal(subscription, days[1], calories: 1700)
    log_meal(subscription, days[2])
    log_meal(subscription, days[0] - 7, calories: 1500, protein: 40)

    expect(report[:meals]).to eq(
      tracker: meals_tracker, days: 3, calories: 1600, protein: 50,
      calories_change: 100, protein_change: 10
    )
  end

  it "leaves out trackers that are off, unlogged or not built in" do
    switched_off = subscribe(sleep_tracker)
    log_sleep(switched_off, days[0], 420)
    switched_off.update!(active: false)
    subscribe(meals_tracker)
    custom = create(:tracker, :custom, user:, key: "meals", fields: meals_tracker.fields)
    log_meal(subscribe(custom), days[0], calories: 500)

    expect(report).to eq(sleep: nil, meals: nil)
  end
end
