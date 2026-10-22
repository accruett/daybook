require "rails_helper"

RSpec.describe Finance::SetBudget, type: :service do
  include ActiveSupport::Testing::TimeHelpers

  let(:user) { create(:user) }

  around { |example| travel_to(Time.zone.local(2026, 10, 22, 18)) { example.run } }

  def set(month: Date.current, amount: "30000", categories: {})
    described_class.call(user:, month:, amount:, categories:)
  end

  it "creates the month's budget from form input, dropping blank categories" do
    budget = set(categories: { "Food" => "8000", "Transport" => "2500.50", "Shopping" => "" })

    expect(budget).to be_persisted
    expect(budget.reload).to have_attributes(month: Date.new(2026, 10, 1), amount: 30_000,
      categories: { "Food" => 8000, "Transport" => 2500.5 })
  end

  it "updates the month's budget when there is one" do
    existing = create(:budget, user:, categories: { "Food" => 8000 })

    budget = set(amount: "25000")

    expect(budget).to eq(existing)
    expect(budget.reload).to have_attributes(amount: 25_000, categories: {})
  end

  it "keeps the categories when none are given" do
    create(:budget, user:, categories: { "Food" => 8000 })

    budget = described_class.call(user:, month: Date.current, amount: "25000")

    expect(budget.reload).to have_attributes(amount: 25_000, categories: { "Food" => 8000 })
  end

  it "updates the budget another request saved first" do
    existing = create(:budget, user:)
    allow(user.budgets).to receive(:find_or_initialize_by)
      .and_return(user.budgets.build(month: Date.current))

    budget = set(amount: "25000")

    expect(budget).to eq(existing)
    expect(budget.reload.amount).to eq(25_000)
  end

  it "leaves other months alone" do
    september = create(:budget, user:, month: Date.new(2026, 9, 1), amount: 20_000)

    set

    expect(september.reload.amount).to eq(20_000)
    expect(user.budgets.count).to eq(2)
  end

  it "returns the unsaved budget with errors when the input is invalid" do
    budget = set(amount: "", categories: { "Food" => "abc" })

    expect(budget).not_to be_persisted
    expect(budget.errors.attribute_names).to include(:amount, :"categories.Food")
  end
end
