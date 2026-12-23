require "rails_helper"

RSpec.describe Evals::LoadCases, type: :service do
  let(:cases) { described_class.call }

  it "fills in what a case leaves out" do
    gym = cases.find { |eval_case| eval_case[:id] == "gym" }

    expect(gym).to eq(
      id: "gym", group: "simple", say: "45 min at the gym", before: [],
      after: [ { "tracker" => "workout", "logged_on" => Date.current.iso8601,
                 "data" => { "duration" => 45, "kind" => "Gym" } } ],
      asked: false, ignore: []
    )
  end

  it "gives every case its own id" do
    expect(cases.pluck(:id)).to eq(cases.pluck(:id).uniq)
  end

  it "only expects entries Daybook would save exactly as written" do
    load Rails.root.join("db/seeds/trackers.rb")
    user = create(:user)

    cases.flat_map { |eval_case| eval_case[:before] + eval_case[:after] }.each do |expected|
      tracker = Tracker.built_in.find_by!(key: expected["tracker"])
      subscription = user.tracker_subscriptions.find_or_create_by!(tracker:) do |new_subscription|
        new_subscription.started_on = 14.days.ago.to_date
      end
      entry = Entries::Create.call(subscription:, logged_on: expected["logged_on"],
        data: expected["data"], note: expected["note"], source: "agent")

      expect(entry.errors.full_messages).to be_empty
      expect(entry.data).to eq(expected["data"])
    end
  end
end
