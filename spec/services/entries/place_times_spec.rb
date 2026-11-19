require "rails_helper"

RSpec.describe Entries::PlaceTimes, type: :service do
  let(:tracker) do
    build(:tracker, fields: [
      { key: "slept_at", label: "Went to bed", type: "datetime" },
      { key: "woke_at", label: "Woke up", type: "datetime" },
      { key: "quality", label: "Quality", type: "choice", options: %w[ Good Poor ] }
    ])
  end
  let(:logged_on) { Date.new(2026, 10, 8) }

  def place(data, stored: {})
    described_class.call(tracker:, data:, logged_on:, stored:)
  end

  it "puts the wake time on the logged day and a bedtime before midnight on the day before" do
    expect(place({ "slept_at" => "23:00", "woke_at" => "06:30", "quality" => "Good" })).to eq(
      "slept_at" => "2026-10-07T23:00:00+05:30", "woke_at" => "2026-10-08T06:30:00+05:30",
      "quality" => "Good"
    )
  end

  it "keeps a bedtime after midnight on the logged day" do
    expect(place({ "slept_at" => "01:00", "woke_at" => "07:00" })).to eq(
      "slept_at" => "2026-10-08T01:00:00+05:30", "woke_at" => "2026-10-08T07:00:00+05:30"
    )
  end

  it "keeps a daytime sleep on the logged day" do
    expect(place({ "slept_at" => "14:00", "woke_at" => "15:00" })).to eq(
      "slept_at" => "2026-10-08T14:00:00+05:30", "woke_at" => "2026-10-08T15:00:00+05:30"
    )
  end

  it "moves a bedtime equal to the wake time to the day before" do
    expect(place({ "slept_at" => "07:00", "woke_at" => "07:00" })).to eq(
      "slept_at" => "2026-10-07T07:00:00+05:30", "woke_at" => "2026-10-08T07:00:00+05:30"
    )
  end

  it "uses the day of the stored wake time when editing" do
    stored = { "slept_at" => "2026-10-08T23:00:00+05:30", "woke_at" => "2026-10-09T06:30:00+05:30" }

    expect(place({ "slept_at" => "23:00", "woke_at" => "06:30" }, stored:)).to eq(stored)
  end

  it "leaves an impossible time for validation to reject" do
    expect(place({ "woke_at" => "25:00" })).to eq("woke_at" => "25:00")
  end

  it "moves the stored wake time's day by the days the entry moved" do
    stored = { "slept_at" => "2026-10-08T23:00:00+05:30", "woke_at" => "2026-10-09T06:30:00+05:30" }
    result = described_class.call(tracker:, data: { "slept_at" => "23:00", "woke_at" => "06:30" },
      logged_on:, stored:, days_moved: -2)

    expect(result).to eq(
      "slept_at" => "2026-10-06T23:00:00+05:30", "woke_at" => "2026-10-07T06:30:00+05:30"
    )
  end

  it "leaves times alone when there is no logged day" do
    result = described_class.call(tracker:, data: { "woke_at" => "06:30" }, logged_on: nil)

    expect(result).to eq("woke_at" => "06:30")
  end
end
