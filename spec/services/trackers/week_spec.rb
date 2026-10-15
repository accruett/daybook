require "rails_helper"

RSpec.describe Trackers::Week, type: :service do
  include ActiveSupport::Testing::TimeHelpers

  # Thursday 8 Oct 2026; the week runs Mon 5 – Sun 11 Oct.
  let(:today) { Date.new(2026, 10, 8) }
  let(:user) { create(:user) }

  around { |example| travel_to(Time.zone.local(2026, 10, 8, 18)) { example.run } }

  def subscribe(tracker, started_on: Date.new(2026, 9, 1), **attributes)
    create(:tracker_subscription, user: user, tracker: tracker, started_on: started_on,
      **attributes)
  end

  it "covers Monday to Sunday of the given week" do
    week = described_class.call(user: user, week_of: today)

    expect(week[:days].first).to eq(Date.new(2026, 10, 5))
    expect(week[:days].last).to eq(Date.new(2026, 10, 11))
    expect(week[:current]).to be(true)
    expect(week[:today]).to eq(today)
  end

  it "lists active habit trackers in catalogue order" do
    second = create(:tracker, name: "Workout", position: 2)
    first = create(:tracker, name: "Sleep", position: 1)
    subscribe(second)
    subscribe(first)
    subscribe(create(:tracker, :finance))
    subscribe(create(:tracker), active: false)
    create(:tracker_subscription, tracker: create(:tracker))

    week = described_class.call(user: user, week_of: today)

    expect(week[:trackers].pluck(:tracker)).to eq([ first, second ])
  end

  it "is empty without active habit trackers" do
    expect(described_class.call(user: user, week_of: today)[:trackers]).to be_empty
  end

  it "marks past days missed, today pending and later days future" do
    subscribe(create(:tracker))

    row = described_class.call(user: user, week_of: today)[:trackers].first

    expect(row[:days].pluck(:state))
      .to eq(%i[ missed missed missed today future future future ])
    expect(row.values_at(:logged, :counted)).to eq([ 0, 4 ])
  end

  it "doesn't count days before the tracker was switched on" do
    subscribe(create(:tracker), started_on: Date.new(2026, 10, 7))

    row = described_class.call(user: user, week_of: today)[:trackers].first

    expect(row[:days].pluck(:state).first(4)).to eq(%i[ before_start before_start missed today ])
    expect(row[:counted]).to eq(2)
  end

  describe "entries" do
    let!(:subscription) { subscribe(create(:tracker), started_on: Date.new(2026, 10, 6)) }

    def log(on, subscription: self.subscription)
      create(:entry, tracker_subscription: subscription, logged_on: on)
    end

    it "loads entries for all trackers in one query" do
      log(today)
      log(today, subscription: subscribe(create(:tracker)))
      queries = []
      count = ->(*, payload) { queries << payload[:sql] if payload[:sql].include?('"entries"') }

      ActiveSupport::Notifications.subscribed(count, "sql.active_record") do
        described_class.call(user: user, week_of: today)
      end

      expect(queries.size).to eq(1)
    end

    it "marks days with entries logged" do
      log(Date.new(2026, 10, 6))
      log(Date.new(2026, 10, 6))
      log(today)
      log(Date.new(2026, 10, 7), subscription: create(:tracker_subscription, started_on: today - 3))

      row = described_class.call(user: user, week_of: today)[:trackers].first

      expect(row[:days].pluck(:state).first(4)).to eq(%i[ before_start logged missed logged ])
      expect(row.values_at(:logged, :counted)).to eq([ 2, 3 ])
    end

    it "groups the week's entries by day, newest first" do
      other = subscribe(create(:tracker))
      tuesday = log(Date.new(2026, 10, 6))
      first = log(today)
      second = log(today, subscription: other)
      log(Date.new(2026, 10, 2), subscription: other)

      week = described_class.call(user: user, week_of: today)

      expect(week[:entries]).to eq(today => [ second, first ], Date.new(2026, 10, 6) => [ tuesday ])
    end

    it "lists only the shown week's entries when paging back" do
      log(today)

      week = described_class.call(user: user, week_of: Date.new(2026, 9, 28))

      expect(week[:entries]).to be_empty
      expect(week[:trackers].first[:logged]).to eq(0)
    end

    it "lets days from the start date to today be logged" do
      row = described_class.call(user: user, week_of: today)[:trackers].first

      expect(row[:days].pluck(:loggable))
        .to eq([ false, true, true, true, false, false, false ])
    end
  end

  it "clamps a future week to the current one" do
    week = described_class.call(user: user, week_of: today + 3.weeks)

    expect(week[:days].first).to eq(Date.new(2026, 10, 5))
  end

  describe "paging" do
    before { subscribe(create(:tracker), started_on: Date.new(2026, 9, 30)) }

    it "has no next week from the current week" do
      expect(described_class.call(user: user, week_of: today)[:next_week]).to be_nil
    end

    it "goes back to the week the tracker started, and no further" do
      week = described_class.call(user: user, week_of: today)
      expect(week[:previous_week]).to eq(Date.new(2026, 9, 28))

      earlier = described_class.call(user: user, week_of: week[:previous_week])
      expect(earlier[:previous_week]).to be_nil
      expect(earlier[:next_week]).to eq(Date.new(2026, 10, 5))
      expect(earlier[:trackers].first[:days].pluck(:state).last(5)).to all(eq(:missed))
    end
  end
end
