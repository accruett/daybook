require "rails_helper"

RSpec.describe Habits::SkipGettingStarted, type: :service do
  include ActiveSupport::Testing::TimeHelpers

  let(:user) { create(:user) }

  it "skips the whole checklist" do
    travel_to(Time.zone.local(2026, 11, 1, 9)) do
      described_class.call(user:)
    end

    expect(user.reload.getting_started["skipped_at"]).to eq("2026-11-01T09:00:00.000+05:30")
  end

  it "adds a step to the skipped steps once" do
    described_class.call(user:, step: "finance")
    described_class.call(user:, step: "agent")
    described_class.call(user:, step: "finance")

    expect(user.reload.getting_started).to eq("skipped_steps" => %w[finance agent])
  end

  it "keeps skipped steps when skipping the whole checklist" do
    described_class.call(user:, step: "finance")
    described_class.call(user:)

    expect(user.reload.getting_started)
      .to include("skipped_steps" => %w[finance], "skipped_at" => be_present)
  end

  it "refuses a step that isn't on the checklist" do
    expect(described_class.call(user:, step: "profile")).to be(false)
    expect(user.reload.getting_started).to eq({})
  end
end
