require "rails_helper"

RSpec.describe Evals::Score, type: :service do
  let(:lunch) { entry("expense", { "amount" => 250, "category" => "Food" }) }
  let(:eval_case) { { after: [ lunch ], asked: false, ignore: [ "item" ] } }

  def entry(tracker, data, logged_on: "2026-12-23", note: nil)
    { "tracker" => tracker, "logged_on" => logged_on, "data" => data, "note" => note }
  end

  def score(entries, asked: false)
    described_class.call(eval_case:, result: { entries:, asked: })
  end

  it "passes when the entries match" do
    expect(score([ lunch ]))
      .to eq(passed: true, missing: [], unexpected: [], asked_correctly: true)
  end

  it "passes whatever an ignored field holds, and 250.0 for 250" do
    actual = entry("expense", { "amount" => 250.0, "category" => "Food", "item" => "lunch" })

    expect(score([ actual ])).to include(passed: true)
  end

  it "fails on a field the case doesn't expect" do
    actual = entry("expense", lunch["data"].merge("merchant" => "Local shop"))

    expect(score([ actual ])).to include(passed: false, missing: [ lunch ], unexpected: [ actual ])
  end

  it "fails on another day" do
    expect(score([ lunch.merge("logged_on" => "2026-12-22") ])).to include(passed: false)
  end

  it "fails on a note the case doesn't expect" do
    expect(score([ lunch.merge("note" => "tasty") ])).to include(passed: false)
  end

  it "fails when an entry is missing" do
    expect(score([])).to include(passed: false, missing: [ lunch ], unexpected: [])
  end

  it "fails when the same entry is logged twice" do
    expect(score([ lunch, lunch ])).to include(passed: false, missing: [], unexpected: [ lunch ])
  end

  it "fails when the agent asked without needing to" do
    expect(score([ lunch ], asked: true)).to include(passed: false, asked_correctly: false)
  end
end
