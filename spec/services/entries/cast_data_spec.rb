require "rails_helper"

RSpec.describe Entries::CastData, type: :service do
  let(:tracker) do
    build(:tracker, fields: [
      { key: "duration", label: "Duration", type: "duration", required: true },
      { key: "woke_at", label: "Woke up", type: "datetime" },
      { key: "pages", label: "Pages", type: "number" },
      { key: "cost", label: "Cost", type: "money" },
      { key: "topic", label: "Topic", type: "text" }
    ])
  end

  def cast(raw)
    described_class.call(tracker: tracker, raw: raw)
  end

  it "leaves non-finite and oversized numbers for the validator" do
    %w[ Infinity -Infinity NaN 1e999 ].each do |input|
      expect(cast(pages: input)).to eq("pages" => input)
    end
  end

  it "turns form input into stored values" do
    expect(cast(
      duration: { hours: "1", minutes: "30" }, woke_at: "2026-10-08T06:45",
      pages: "12", cost: "499.50", topic: "  Rails  "
    )).to eq(
      "duration" => 90, "woke_at" => "2026-10-08T06:45:00+05:30",
      "pages" => 12, "cost" => 499.5, "topic" => "Rails"
    )
  end

  it "keeps stored values as they are" do
    stored = { "duration" => 45, "woke_at" => "2026-10-08T06:45:00+05:30", "pages" => 2.5 }

    expect(cast(stored)).to eq(stored)
  end

  it "keeps decimals and minutes-only durations" do
    expect(cast(duration: { hours: "", minutes: "45" }, pages: "2.5"))
      .to eq("duration" => 45, "pages" => 2.5)
  end

  it "drops blank values" do
    expect(cast(duration: { hours: "", minutes: "" }, topic: " ", pages: "")).to eq({})
  end

  it "leaves input it can't read for validation to reject" do
    expect(cast(duration: { hours: "1.5" }, pages: "many", woke_at: "yesterday")).to eq(
      "duration" => { "hours" => "1.5" }, "pages" => "many", "woke_at" => "yesterday"
    )
  end

  it "keeps unknown keys so validation can reject them" do
    expect(cast(duration: 30, mood: "Great")).to eq("duration" => 30, "mood" => "Great")
  end
end
