require "rails_helper"

RSpec.describe Finance::CopyBudget, type: :service do
  include ActiveSupport::Testing::TimeHelpers

  let(:user) { create(:user) }

  around { |example| travel_to(Time.zone.local(2026, 10, 22, 18)) { example.run } }

  def copy(month: Date.current)
    described_class.call(user:, month:)
  end

  it "copies the latest earlier budget into the current month" do
    create(:budget, user:, month: Date.new(2026, 7, 1), amount: 10_000)
    create(:budget, user:, month: Date.new(2026, 8, 1), amount: 20_000,
      categories: { "Food" => 5000 })

    budget = copy

    expect(budget).to eq(user.budgets.find_by!(month: Date.new(2026, 10, 1)))
    expect(budget).to have_attributes(amount: 20_000, categories: { "Food" => 5000 })
  end

  it "returns the budget another request copied first" do
    create(:budget, user:, month: Date.new(2026, 9, 1), amount: 20_000)
    october = create(:budget, user:, amount: 30_000)
    allow(user.budgets).to receive(:find_by).and_return(nil)

    expect(copy).to eq(october)
    expect(user.budgets.count).to eq(2)
  end

  it "returns a month's own budget and leaves it alone" do
    create(:budget, user:, month: Date.new(2026, 9, 1), amount: 20_000)
    october = create(:budget, user:, amount: 30_000)

    expect(copy).to eq(october)
    expect(october.reload.amount).to eq(30_000)
    expect(user.budgets.count).to eq(2)
  end

  it "returns a past month's own budget" do
    september = create(:budget, user:, month: Date.new(2026, 9, 1))

    expect(copy(month: Date.new(2026, 9, 15))).to eq(september)
  end

  it "doesn't copy into a past month" do
    create(:budget, user:, month: Date.new(2026, 7, 1))

    expect(copy(month: Date.new(2026, 9, 1))).to be_nil
    expect(user.budgets.count).to eq(1)
  end

  it "is nil without an earlier budget" do
    create(:budget, user:, month: Date.new(2026, 11, 1))
    create(:budget, month: Date.new(2026, 9, 1))

    expect(copy).to be_nil
    expect(user.budgets.count).to eq(1)
  end
end
