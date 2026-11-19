require "rails_helper"

# == Schema Information
#
# Table name: entries
# Database name: primary
#
#  id                      :bigint           not null, primary key
#  data                    :jsonb            not null
#  logged_on               :date             not null
#  note                    :text
#  source                  :string           default("web"), not null
#  created_at              :datetime         not null
#  updated_at              :datetime         not null
#  source_id               :bigint
#  tracker_subscription_id :bigint           not null
#
# Indexes
#
#  index_entries_on_tracker_subscription_id_and_logged_on  (tracker_subscription_id,logged_on)
#
# Foreign Keys
#
#  fk_rails_...  (tracker_subscription_id => tracker_subscriptions.id)
#
RSpec.describe Entry, type: :model do
  include ActiveSupport::Testing::TimeHelpers

  around { |example| travel_to(Time.zone.local(2026, 10, 8, 18)) { example.run } }

  let(:tracker) do
    create(:tracker, fields: [
      { key: "duration", label: "Duration", type: "duration", required: true },
      { key: "start", label: "Start", type: "time" },
      { key: "woke_at", label: "Woke up", type: "datetime" },
      { key: "pages", label: "Pages", type: "number" },
      { key: "topic", label: "Topic", type: "text" },
      { key: "focus", label: "Focus", type: "choice", options: %w[ Low High ] },
      { key: "cost", label: "Cost", type: "money" }
    ])
  end
  let(:subscription) do
    create(:tracker_subscription, tracker: tracker, started_on: Date.new(2026, 10, 1))
  end

  def build_entry(data = { duration: 30 }, **attributes)
    build(:entry, tracker_subscription: subscription, data: data, **attributes)
  end

  it { is_expected.to belong_to(:tracker_subscription) }
  it { is_expected.to validate_presence_of(:logged_on) }
  it { is_expected.to validate_length_of(:note).is_at_most(300) }

  it "reaches its user and tracker through the subscription" do
    entry = create(:entry, tracker_subscription: subscription)

    expect(entry.tracker).to eq(tracker)
    expect(entry.user).to eq(subscription.user)
    expect(subscription.user.entries).to contain_exactly(entry)
  end

  it "blanks an empty note" do
    expect(build_entry(note: "  ").note).to be_nil
  end

  it "is destroyed with its subscription" do
    create(:entry, tracker_subscription: subscription)

    expect { subscription.destroy }.to change(described_class, :count).by(-1)
  end

  it "requires data to be a JSON object in the database" do
    entry = create(:entry, tracker_subscription: subscription)

    expect { entry.update_column(:data, []) }
      .to raise_error(ActiveRecord::StatementInvalid, /entries_data_is_object/)
  end

  describe "logged day" do
    it "allows today and days since the tracker started" do
      expect(build_entry(logged_on: Date.new(2026, 10, 8))).to be_valid
      expect(build_entry(logged_on: Date.new(2026, 10, 1))).to be_valid
    end

    it "rejects future days and days before the tracker started" do
      [ Date.new(2026, 10, 9), Date.new(2026, 9, 30) ].each do |date|
        entry = build_entry(logged_on: date)

        expect(entry).not_to be_valid
        expect(entry.errors[:logged_on]).to eq([ "isn't a day you can log" ])
      end
    end

    it "rejects a tracker that's switched off" do
      subscription.update!(active: false)

      expect(build_entry).not_to be_valid
    end

    it "accepts a money tracker on a day before it started" do
      money = create(:tracker_subscription, tracker: create(:tracker, :finance))

      entry = build(:entry, tracker_subscription: money, logged_on: Date.new(2026, 9, 1),
        data: { amount: 100 })

      expect(entry).to be_valid
    end

    it "still allows editing once the day is no longer loggable" do
      entry = create(:entry, tracker_subscription: subscription)
      subscription.update!(active: false)

      expect(entry.update(note: "Edited")).to be(true)
    end
  end

  describe "editing" do
    it "moves the entry to another day it can be logged on" do
      entry = create(:entry, tracker_subscription: subscription)

      expect(entry.update(logged_on: Date.new(2026, 10, 2))).to be(true)
    end

    it "says why it can't move an entry on a switched-off tracker" do
      entry = create(:entry, tracker_subscription: subscription)
      subscription.update!(active: false)

      expect(entry.update(logged_on: Date.new(2026, 10, 2))).to be(false)
      expect(entry.errors[:logged_on])
        .to eq([ "can't move to another day while the tracker is switched off" ])
    end

    it "refuses to move the entry to a day it can't be logged on" do
      entry = create(:entry, tracker_subscription: subscription)

      expect(entry.update(logged_on: Date.new(2026, 10, 9))).to be(false)
      expect(entry.errors[:logged_on]).to eq([ "isn't a day you can log" ])
    end
  end

  describe "data" do
    it "accepts a value of the right type for every field" do
      entry = build_entry({
        duration: 90, start: "06:30", woke_at: "2026-10-08T06:45:00+05:30",
        pages: 12.5, topic: "Rails", focus: "High", cost: 499.5
      })

      expect(entry).to be_valid
    end

    it "requires required fields" do
      entry = build_entry({ topic: "Rails" })

      expect(entry).not_to be_valid
      expect(entry.errors[:"data.duration"]).to eq([ "can't be blank" ])
    end

    it "rejects a datetime without a UTC offset" do
      entry = build_entry({ duration: 90, woke_at: "2026-10-08T06:45" })

      expect(entry).not_to be_valid
      expect(entry.errors[:"data.woke_at"]).to eq([ "must be a date and time" ])
    end

    it "rejects values of the wrong type" do
      entry = build_entry({
        duration: "90", start: "6.30", woke_at: "yesterday", pages: "many",
        topic: "x" * 501, focus: "Medium", cost: "499"
      })

      expect(entry).not_to be_valid
      expect(entry.errors.to_hash.transform_values(&:first)).to include(
        "data.duration": "must be a number of minutes",
        "data.start": "must be a time like 06:30",
        "data.woke_at": "must be a date and time",
        "data.pages": "must be a number",
        "data.topic": "is too long",
        "data.focus": "must be one of Low, High",
        "data.cost": "must be an amount above 0"
      )
    end

    it "rejects an amount that's zero, negative or past paise" do
      [ 0, -500, 10.555 ].each do |cost|
        expect(build_entry({ duration: 30, cost: })).not_to be_valid
      end
    end

    it "rejects a duration longer than a day" do
      expect(build_entry({ duration: 24 * 60 + 1 })).not_to be_valid
    end

    it "rejects unknown fields" do
      entry = build_entry({ duration: 30, mood: "Great" })

      expect(entry).not_to be_valid
      expect(entry.errors[:data]).to eq([ "has unknown fields: mood" ])
    end

    it "must be an object" do
      entry = build_entry([])

      expect(entry).not_to be_valid
      expect(entry.errors[:data]).to eq([ "must be an object" ])
    end
  end
end
