require "rails_helper"

RSpec.describe Entries::Update, type: :service do
  let(:entry) { create(:entry, data: { duration: 30 }, note: "First") }

  it "replaces the data and note" do
    described_class.call(entry: entry, data: { duration: { hours: "2", minutes: "" } }, note: "")

    expect(entry.reload).to have_attributes(data: { "duration" => 120 }, note: nil)
  end

  it "keeps the note when none is given" do
    described_class.call(entry: entry, data: { duration: 45 })

    expect(entry.reload).to have_attributes(data: { "duration" => 45 }, note: "First")
  end

  it "keeps stored values for fields that aren't submitted" do
    entry.tracker.update!(fields: entry.tracker.fields + [
      { "key" => "topic", "label" => "Topic", "type" => "text", "required" => false }
    ])
    entry.update!(data: { duration: 30, topic: "Rails" })

    described_class.call(entry: entry, data: { duration: 45 })

    expect(entry.reload.data).to eq("duration" => 45, "topic" => "Rails")
  end

  it "moves the entry to the day it's given and keeps the day when none is given" do
    described_class.call(entry: entry, data: {}, logged_on: Date.current - 1)
    expect(entry.reload.logged_on).to eq(Date.current - 1)

    described_class.call(entry: entry, data: { duration: 45 })
    expect(entry.reload.logged_on).to eq(Date.current - 1)
  end

  describe "moving a sleep" do
    let(:sleep_entry) do
      tracker = create(:tracker, fields: [
        { key: "slept_at", label: "Went to bed", type: "datetime", required: true },
        { key: "woke_at", label: "Woke up", type: "datetime", required: true }
      ])
      create(:entry, logged_on: Date.current - 1, tracker_subscription:
        create(:tracker_subscription, tracker:, started_on: Date.current - 7),
        data: { slept_at: "2026-10-06T23:00:00+05:30", woke_at: "2026-10-07T06:30:00+05:30" })
    end

    it "moves the times it isn't sent by the same number of days" do
      described_class.call(entry: sleep_entry, data: {}, logged_on: Date.current - 3)

      expect(sleep_entry.reload.data).to eq(
        "slept_at" => "2026-10-04T23:00:00+05:30", "woke_at" => "2026-10-05T06:30:00+05:30"
      )
    end

    it "keeps the times it's sent as they are" do
      described_class.call(entry: sleep_entry, logged_on: Date.current - 3,
        data: { woke_at: "2026-10-05T07:00:00+05:30" })

      expect(sleep_entry.reload.data).to eq(
        "slept_at" => "2026-10-04T23:00:00+05:30", "woke_at" => "2026-10-05T07:00:00+05:30"
      )
    end
  end

  it "returns the entry with errors when invalid" do
    result = described_class.call(entry: entry, data: { duration: { minutes: "" } })

    expect(result).to eq(entry)
    expect(result.errors).to include(:"data.duration")
    expect(entry.reload.data).to eq("duration" => 30)
  end
end
