require "rails_helper"

RSpec.describe "Tracker catalogue seeds", type: :model do
  let(:seed_file) { Rails.root.join("db/seeds/trackers.rb") }

  it "creates valid built-in habit and finance trackers and can be re-run" do
    2.times { load seed_file }

    expect(Tracker.built_in.habit.ordered.pluck(:key))
      .to eq(%w[ deep_work learning reading screen_time offline_time mindfulness sleep workout
                 meals ])
    expect(Tracker.built_in.finance.ordered.pluck(:key)).to eq(%w[ income expense investment ])
    expect(Tracker.count).to eq(12)
    expect(Tracker.all).to all(be_valid)
  end

  it "gives Expense an optional field for what was bought" do
    load seed_file

    item = Tracker.built_in.find_by(key: "expense").fields.find { |field| field["key"] == "item" }
    expect(item).to include("label" => "What", "type" => "text")
    expect(item["required"]).to be_nil
  end

  it "gives every built-in tracker a suggestion for Accru AI" do
    load seed_file

    expect(Tracker.built_in.where(suggestion: [ nil, "" ])).to be_empty
  end
end
