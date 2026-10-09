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

  it "returns the entry with errors when invalid" do
    result = described_class.call(entry: entry, data: { duration: { minutes: "" } })

    expect(result).to eq(entry)
    expect(result.errors).to include(:"data.duration")
    expect(entry.reload.data).to eq("duration" => 30)
  end
end
