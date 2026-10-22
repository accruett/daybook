require "rails_helper"

RSpec.describe Finance::BudgetStatus, type: :service do
  include ActiveSupport::Testing::TimeHelpers

  let(:user) { create(:user) }
  let!(:expense) do
    create(:tracker_subscription, user:, tracker: create(:tracker, :expense))
  end

  around { |example| travel_to(Time.zone.local(2026, 10, 22, 18)) { example.run } }

  def spend(amount, category, on: Date.current)
    create(:entry, tracker_subscription: expense, logged_on: on, data: { amount:, category: })
  end

  def status(month: Date.current)
    budget = user.budgets.find_by(month: month.beginning_of_month)
    described_class.call(budget:, month: Finance::Month.call(user:, month:))
  end

  it "is nil without a budget" do
    expect(status).to be_nil
  end

  it "counts every expense of the month against the budget, with what's left a day" do
    create(:budget, user:, amount: 30_000)
    spend(15_000, "Other", on: Date.new(2026, 10, 1))
    spend(6_450, "Food")
    spend(999, "Food", on: Date.new(2026, 9, 30))

    expect(status).to eq(amount: 30_000, spent: 21_450,
      left: 8_550, days_left: 10, per_day: 855, categories: [])
  end

  it "shows each category's budget, most used first" do
    create(:budget, user:, categories: { "Food" => 8000, "Transport" => 3000, "Shopping" => 5000 })
    spend(6_200, "Food")
    spend(3_400, "Transport")

    expect(status[:categories]).to eq([
      { category: "Transport", budget: 3000, spent: 3400, left: -400 },
      { category: "Food", budget: 8000, spent: 6200, left: 1800 },
      { category: "Shopping", budget: 5000, spent: 0, left: 5000 }
    ])
  end

  it "has no days left or daily amount for a past month" do
    create(:budget, user:, month: Date.new(2026, 9, 1))

    expect(status(month: Date.new(2026, 9, 1))).to include(days_left: nil, per_day: nil)
  end

  it "has no daily amount once the budget is spent" do
    create(:budget, user:, amount: 1_000)
    spend(1_200, "Food")

    expect(status).to include(left: -200, days_left: 10, per_day: nil)
  end
end
