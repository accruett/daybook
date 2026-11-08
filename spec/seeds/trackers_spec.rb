require "rails_helper"
require "fugit"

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

  it "gives every built-in tracker a reminder, at one of the three send times" do
    load seed_file

    expect(Tracker.built_in.where(reminders: [])).to be_empty
    expect(Tracker.built_in.flat_map(&:reminders).pluck("hour").uniq).to contain_exactly(9, 15, 21)
  end

  it "sends reminders at those times in India time, matching the recurring schedule" do
    load seed_file
    tasks = Rails.application.config_for(:recurring, env: "production")
    cron = Fugit.parse(tasks[:reminders_send][:schedule])

    expect(cron.timezone.name).to eq("Asia/Kolkata")
    expect(cron.hours).to match_array(Tracker.built_in.flat_map(&:reminders).pluck("hour").uniq)
  end

  it "reminds about Income only on Mondays" do
    load seed_file

    expect(Tracker.built_in.find_by(key: "income").reminders)
      .to contain_exactly(include("hour" => 21, "wday" => 1))
  end

  it "only checks reminders against real choice options" do
    load seed_file

    Tracker.built_in.find_each do |tracker|
      tracker.reminders.each do |reminder|
        reminder.fetch("logged_with", {}).each do |key, option|
          field = tracker.fields.find { |candidate| candidate["key"] == key }
          expect(field["options"]).to include(option)
        end
      end
    end
  end
end
