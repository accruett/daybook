require "rails_helper"

RSpec.describe "Tracker catalogue seeds", type: :model do
  let(:seed_file) { Rails.root.join("db/seeds/trackers.rb") }

  it "creates valid built-in habit trackers and can be re-run" do
    2.times { load seed_file }

    expect(Tracker.built_in.habit.pluck(:key))
      .to eq(%w[ coding communication_practice sleep workout ])
    expect(Tracker.all).to all(be_valid)
  end
end
