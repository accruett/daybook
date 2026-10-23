require "rails_helper"

RSpec.describe Agents::ListEntriesTool, type: :model do
  include ActiveSupport::Testing::TimeHelpers

  let(:user) { create(:user) }
  let(:tracker) { create(:tracker, name: "Coding") }
  let(:subscription) do
    create(:tracker_subscription, user:, tracker:, started_on: Date.new(2026, 9, 1))
  end
  let(:tool) { described_class.new(user:) }

  around { |example| travel_to(Time.zone.local(2026, 10, 8, 18)) { example.run } }

  def entry_on(day, subscription: self.subscription, note: nil)
    create(:entry, tracker_subscription: subscription, logged_on: Date.new(2026, 10, day), note:)
  end

  it "lists the last 7 days, newest day and entry first" do
    older = entry_on(2, note: "Rails")
    earlier_today = entry_on(8)
    later_today = entry_on(8)
    entry_on(1)

    result = tool.call

    expect(result).to include(from: "2026-10-02", to: "2026-10-08")
    expect(result[:entries].pluck(:id)).to eq([ later_today.id, earlier_today.id, older.id ])
    expect(result[:entries].last).to eq(id: older.id, tracker_key: tracker.key,
      tracker: "Coding", logged_on: "2026-10-02", data: { "duration" => 45 }, note: "Rails")
  end

  it "lists a chosen range of one tracker, including a switched-off one" do
    sleep_tracker = create(:tracker, name: "Sleep")
    sleep_subscription = create(:tracker_subscription, user:, tracker: sleep_tracker,
      started_on: Date.new(2026, 9, 1))
    slept = entry_on(3, subscription: sleep_subscription)
    entry_on(1, subscription: sleep_subscription)
    sleep_subscription.update!(active: false)
    entry_on(3)

    result = tool.call(from: "2026-10-02", to: "2026-10-04", tracker_key: sleep_tracker.key)

    expect(result[:entries].pluck(:id)).to eq([ slept.id ])
  end

  it "lists at most #{described_class::MAX_ENTRIES} entries, newest first" do
    create_list(:entry, described_class::MAX_ENTRIES, tracker_subscription: subscription,
      logged_on: Date.new(2026, 10, 8))
    entry_on(7)

    result = tool.call

    expect(result[:entries].size).to eq(described_class::MAX_ENTRIES)
    expect(result[:entries].pluck(:logged_on).uniq).to eq([ "2026-10-08" ])
    expect(result[:more]).to eq("Only the newest 30 are listed. Ask for fewer days or one " \
      "tracker_key to see the rest.")
  end

  it "says nothing more when every entry is listed" do
    create_list(:entry, described_class::MAX_ENTRIES, tracker_subscription: subscription,
      logged_on: Date.new(2026, 10, 8))

    expect(tool.call).not_to have_key(:more)
  end

  it "leaves out other users' entries" do
    create(:entry)

    expect(tool.call[:entries]).to be_empty
  end

  it "refuses from after to" do
    expect(tool.call(from: "2026-10-08", to: "2026-10-07"))
      .to eq(error: "from 2026-10-08 is after to 2026-10-07.")
  end

  it "refuses more than 14 days at a time" do
    expect(tool.call(from: "2026-09-25")).not_to have_key(:error)
    expect(tool.call(from: "2026-09-24")).to eq(error: "Ask for 14 days or fewer at a time.")
  end

  it "refuses a date that doesn't exist" do
    expect(tool.call(to: "2026-02-30")).to eq(error: "from and to must be real dates.")
  end
end
