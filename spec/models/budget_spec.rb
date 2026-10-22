require "rails_helper"

RSpec.describe Budget, type: :model do
  include ActiveSupport::Testing::TimeHelpers

  around { |example| travel_to(Time.zone.local(2026, 10, 22, 18)) { example.run } }

  it "stores the first day of its month" do
    expect(create(:budget, month: Date.new(2026, 10, 22)).month).to eq(Date.new(2026, 10, 1))
  end

  it "allows one budget per user per month" do
    budget = create(:budget)

    expect { create(:budget, user: budget.user) }.to raise_error(ActiveRecord::RecordNotUnique)
    expect(create(:budget)).to be_persisted
  end

  it "needs an amount above 0" do
    budget = build(:budget, amount: 0)

    expect(budget).not_to be_valid
    expect(budget.errors[:amount]).to be_present
  end

  it "takes amounts for expense categories" do
    expect(build(:budget, categories: { "Food" => 8000, "Transport" => 2500.5 })).to be_valid
  end

  it "refuses a category that isn't an expense option" do
    budget = build(:budget, categories: { "Pets" => 1000 })

    expect(budget).not_to be_valid
    expect(budget.errors[:categories]).to eq([ "has an unknown category: Pets" ])
  end

  it "refuses a category amount that isn't money above 0" do
    budget = build(:budget, categories: { "Food" => 0, "Transport" => 1.234, "Other" => "lots" })

    expect(budget).not_to be_valid
    expect(budget.errors.attribute_names)
      .to contain_exactly(:"categories.Food", :"categories.Transport", :"categories.Other")
  end

  it "refuses categories adding up to more than the amount" do
    budget = build(:budget, amount: 10_000, categories: { "Food" => 8000, "Transport" => 3000 })

    expect(budget).not_to be_valid
    expect(budget.errors[:categories]).to eq([ "add up to more than the monthly budget" ])
  end

  it "takes categories in paise adding up to exactly the amount" do
    expect(build(:budget, amount: 0.3, categories: { "Food" => 0.1, "Transport" => 0.2 }))
      .to be_valid
  end

  describe ".as_of" do
    it "finds the month's budget, or the latest one before it" do
      user = create(:user)
      september = create(:budget, user:, month: Date.new(2026, 9, 1))
      create(:budget, user:, month: Date.new(2026, 11, 1))

      expect(user.budgets.as_of(Date.new(2026, 10, 1)).first).to eq(september)
    end
  end
end
