require "rails_helper"

RSpec.describe Entries::Create, type: :service do
  let(:subscription) { create(:tracker_subscription) }

  it "logs an entry with cast data" do
    entry = described_class.call(subscription: subscription, logged_on: Date.current,
      data: { duration: { hours: "1", minutes: "5" } }, note: "Good session")

    expect(entry).to be_persisted
    expect(entry).to have_attributes(logged_on: Date.current, data: { "duration" => 65 },
      note: "Good session", tracker_subscription: subscription)
  end

  it "allows several entries on one day" do
    2.times do
      described_class.call(subscription: subscription, logged_on: Date.current,
        data: { duration: 30 })
    end

    expect(subscription.entries.count).to eq(2)
  end

  it "returns an unsaved entry with errors when invalid" do
    entry = described_class.call(subscription: subscription, logged_on: Date.current, data: {})

    expect(entry).not_to be_persisted
    expect(entry.errors).to include(:"data.duration")
  end
end
