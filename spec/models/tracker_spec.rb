require "rails_helper"

# == Schema Information
#
# Table name: trackers
# Database name: primary
#
#  id          :bigint           not null, primary key
#  color       :string           not null
#  description :text
#  fields      :jsonb            not null
#  icon        :string           not null
#  key         :string           not null
#  name        :string           not null
#  position    :integer          default(0), not null
#  reminders   :jsonb            not null
#  section     :string           default("habit"), not null
#  suggestion  :string
#  created_at  :datetime         not null
#  updated_at  :datetime         not null
#  user_id     :bigint
#
# Indexes
#
#  index_trackers_on_user_id_and_key  (user_id,key) UNIQUE NULLS NOT DISTINCT
#
# Foreign Keys
#
#  fk_rails_...  (user_id => users.id)
#
RSpec.describe Tracker, type: :model do
  subject { build(:tracker) }

  it { is_expected.to belong_to(:user).optional }
  it { is_expected.to have_many(:tracker_subscriptions).dependent(:destroy) }
  it { is_expected.to validate_presence_of(:name) }
  it { is_expected.to validate_presence_of(:icon) }
  it { is_expected.to validate_inclusion_of(:color).in_array(Tracker::COLORS) }
  it { is_expected.to validate_uniqueness_of(:key).scoped_to(:user_id) }

  it "accepts only habit and finance sections" do
    expect(build(:tracker, section: "finance")).to be_valid
    expect(build(:tracker, section: "other")).not_to be_valid
  end

  it "requires a snake_case key" do
    expect(build(:tracker, key: "Sleep Tracker")).not_to be_valid
  end

  it "lets a user reuse a built-in key for their own tracker" do
    create(:tracker, key: "sleep")

    expect(build(:tracker, user: create(:user), key: "sleep")).to be_valid
  end

  it "enforces unique built-in keys in the database" do
    create(:tracker, key: "sleep")
    duplicate = build(:tracker, key: "sleep")

    expect { duplicate.save(validate: false) }.to raise_error(ActiveRecord::RecordNotUnique)
  end

  describe "fields" do
    def tracker_with(fields)
      build(:tracker, fields: fields)
    end

    it "accepts a valid definition and stores string keys" do
      tracker = tracker_with([
        { key: "slept_at", label: "Went to bed", type: "datetime", required: true },
        { key: "quality", label: "Quality", type: "choice", options: %w[ Poor Good ] }
      ])

      expect(tracker).to be_valid
      expect(tracker.fields.first["key"]).to eq("slept_at")
    end

    it "accepts no fields" do
      expect(tracker_with([])).to be_valid
    end

    it "rejects something other than a list" do
      expect(tracker_with({ key: "x" })).not_to be_valid
    end

    it "rejects a field with a bad key, a missing label or an unknown type" do
      tracker = tracker_with([ { key: "Bad Key", label: "", type: "colour" } ])

      expect(tracker).not_to be_valid
      expect(tracker.errors[:fields].join).to include("key", "label", "type")
    end

    it "requires options for a choice field" do
      expect(tracker_with([ { key: "q", label: "Q", type: "choice" } ])).not_to be_valid
      expect(tracker_with([ { key: "q", label: "Q", type: "choice", options: [] } ]))
        .not_to be_valid
    end

    it "rejects duplicate field keys" do
      field = { key: "duration", label: "Duration", type: "duration" }
      tracker = tracker_with([ field, field ])

      expect(tracker).not_to be_valid
      expect(tracker.errors[:fields]).to include("have duplicate keys")
    end
  end

  describe ".available_to" do
    it "returns built-in trackers and the user's own, not other users'" do
      user = create(:user)
      built_in = create(:tracker)
      own = create(:tracker, user: user)
      create(:tracker, :custom)

      expect(described_class.available_to(user)).to contain_exactly(built_in, own)
    end
  end

  describe "#field_labels" do
    it "lists the labels in order" do
      tracker = build(:tracker, fields: [
        { key: "a", label: "First", type: "text" }, { key: "b", label: "Second", type: "text" }
      ])

      expect(tracker.field_labels).to eq(%w[ First Second ])
    end
  end
end
