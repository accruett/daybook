require "rails_helper"

RSpec.describe Finance::Month, type: :service do
  include ActiveSupport::Testing::TimeHelpers

  let(:user) { create(:user) }
  let(:income) { subscribe("income") }
  let(:expense) { subscribe("expense") }

  around { |example| travel_to(Time.zone.local(2026, 10, 9, 18)) { example.run } }

  def subscribe(key)
    create(:tracker_subscription, user: user, tracker: create(:tracker, :finance, key: key))
  end

  def log(subscription, amount, on: Date.current, **data)
    build(:entry, tracker_subscription: subscription, logged_on: on, data: { amount:, **data })
      .tap { |entry| entry.save!(validate: false) }
  end

  it "totals the month's entries per tracker and what's left over" do
    log(income, 80_000)
    log(expense, 1_120)
    log(expense, 380.5)
    log(subscribe("investment"), 10_000)

    month = described_class.call(user: user, month: Date.current)

    expect(month.values_at(:income, :expense, :investment).pluck(:total))
      .to eq([ 80_000, 1_500.5, 10_000 ])
    expect(month[:left_over]).to eq(68_499.5)
  end

  it "covers only the given month, newest first" do
    log(expense, 100, on: Date.new(2026, 9, 30))
    older = log(expense, 200, on: Date.new(2026, 10, 1))
    newer = log(expense, 300, on: Date.new(2026, 10, 9))

    expect(described_class.call(user: user, month: Date.current)[:expense][:entries])
      .to eq([ newer, older ])
  end

  it "keeps entries of trackers that are switched off" do
    log(expense, 100)
    expense.update!(active: false)

    expect(described_class.call(user: user, month: Date.current)[:expense][:total])
      .to eq(100)
  end

  it "ignores other users' entries" do
    expense
    log(create(:tracker_subscription, tracker: expense.tracker), 999)

    expect(described_class.call(user: user, month: Date.current)[:expense][:entries]).to be_empty
  end

  it "includes every finance tracker even with nothing logged" do
    income = described_class.call(user: user, month: Date.current)[:income]

    expect(income).to eq(entries: [], total: 0)
  end

  it "clamps a future month to the current one" do
    month = described_class.call(user: user, month: Date.new(2027, 1, 1))

    expect(month[:date]).to eq(Date.new(2026, 10, 1))
    expect(month[:current]).to be(true)
  end
end
