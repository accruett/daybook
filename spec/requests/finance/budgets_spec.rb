require "rails_helper"

RSpec.describe "Finance budget", type: :request do
  include ActiveSupport::Testing::TimeHelpers

  let(:user) { create(:user) }
  let(:turbo_stream) { { "Accept" => "text/vnd.turbo-stream.html, text/html" } }
  let!(:trackers) do
    [ create(:tracker, :finance, key: "income"), create(:tracker, :expense),
      create(:tracker, :finance, key: "investment") ]
  end
  let(:expense) { user.tracker_subscriptions.find_by!(tracker: trackers.second) }

  around { |example| travel_to(Time.zone.local(2026, 10, 22, 18)) { example.run } }

  before do
    Finance::Enable.call(user:)
    sign_in(user)
  end

  it "redirects guests to sign in" do
    delete session_path

    get budget_finance_path

    expect(response).to redirect_to(new_session_path)
  end

  it "answers 404 while Finance is off" do
    Finance::Disable.call(user:)

    get budget_finance_path
    expect(response).to have_http_status(:not_found)

    patch budget_finance_path, headers: turbo_stream, params: { budget: { amount: "20000" } }
    expect(response).to have_http_status(:not_found)
    expect(user.budgets).to be_empty
  end

  it "offers to set a budget on the Finance page" do
    get finance_path

    budget = ".col-lg-6:first-child [aria-labelledby=budget-title]"
    assert_select budget, text: /No budget for October yet/
    assert_select "#{budget} a[href='#{budget_finance_path(month: "2026-10")}']",
      text: "Set a budget"
  end

  it "shows what's left of the budget under the summary, with categories collapsed" do
    create(:budget, user:, amount: 30_000, categories: { "Food" => 8000 })
    create(:entry, tracker_subscription: expense, data: { amount: 6_200, category: "Food" })

    get finance_path

    assert_select "[aria-labelledby=budget-title] .db-stat-value", text: "₹23,800 left"
    assert_select "[aria-labelledby=budget-title]", text: /10 days left\s+about ₹2,380 a day/
    assert_select "[aria-labelledby=budget-title] details:not([open]) > summary",
      text: "By category"
    assert_select "[aria-labelledby=budget-title] details li", text: /Food\s+₹1,800 left/
  end

  it "shows no category toggle for a budget without categories" do
    create(:budget, user:, amount: 30_000)

    get finance_path

    assert_select "[aria-labelledby=budget-title] details", count: 0
  end

  it "copies the latest earlier budget into the month on a visit" do
    create(:budget, user:, month: Date.new(2026, 8, 1), amount: 25_000,
      categories: { "Food" => 7500.5 })

    get finance_path

    expect(user.budgets.find_by!(month: Date.new(2026, 10, 1)))
      .to have_attributes(amount: 25_000, categories: { "Food" => 7500.5 })
    assert_select "[aria-labelledby=budget-title] .db-stat-value", text: "₹25,000 left"
  end

  it "doesn't copy a budget into a past month on a visit" do
    create(:budget, user:, month: Date.new(2026, 7, 1))

    get finance_path(month: "2026-09")

    expect(user.budgets.count).to eq(1)
    assert_select "[aria-labelledby=budget-title]", text: /No budget for September yet/
  end

  it "changes only the month that's saved" do
    create(:budget, user:, month: Date.new(2026, 1, 1), amount: 30_000)
    get finance_path

    patch budget_finance_path(month: "2026-08"), headers: turbo_stream,
      params: { budget: { amount: "20000", categories: { "Food" => "" } } }

    expect(user.budgets.order(:month).pluck(:month, :amount)).to eq([
      [ Date.new(2026, 1, 1), 30_000 ], [ Date.new(2026, 8, 1), 20_000 ],
      [ Date.new(2026, 10, 1), 30_000 ]
    ])
  end

  it "opens the form in the entry modal, filled from the month's budget" do
    create(:budget, user:, amount: 25_000, categories: { "Food" => 7500.5 })

    get budget_finance_path(month: "2026-10")

    assert_select "turbo-frame#entry_modal form[action='#{budget_finance_path(month: "2026-10")}']"
    assert_select "#entry-modal-title", text: "October 2026 budget"
    assert_select "input[name='budget[amount]'][value='25000']"
    assert_select "input[name='budget[categories][Food]'][value='7500.5']"
    assert_select "input[name='budget[categories][Transport]']:not([value])"
  end

  it "opens the form with the budget carried into the current month" do
    create(:budget, user:, month: Date.new(2026, 8, 1), amount: 25_000)

    get budget_finance_path(month: "2026-10")

    assert_select "input[name='budget[amount]'][value='25000']"
  end

  it "opens an empty form for a month without a budget" do
    get budget_finance_path(month: "2026-10")

    assert_select "input[name='budget[amount]']:not([value])"
  end

  it "saves the month's budget, then refreshes the page with a toast" do
    patch budget_finance_path(month: "2026-09"), headers: turbo_stream,
      params: { budget: { amount: "20000", categories: { "Food" => "5000", "Other" => "" } } }

    expect(user.budgets.sole).to have_attributes(month: Date.new(2026, 9, 1), amount: 20_000,
      categories: { "Food" => 5000 })
    expect(response.body).to include('action="refresh"', "Budget saved.")
  end

  it "keeps a future month's budget in the current month" do
    patch budget_finance_path(month: "2027-01"), headers: turbo_stream,
      params: { budget: { amount: "20000", categories: { "Food" => "" } } }

    expect(user.budgets.sole.month).to eq(Date.new(2026, 10, 1))
  end

  it "re-renders the form with errors when the budget is invalid" do
    patch budget_finance_path(month: "2026-10"), headers: turbo_stream,
      params: { budget: { amount: "1000", categories: { "Food" => "5000" } } }

    expect(response).to have_http_status(:unprocessable_content)
    expect(user.budgets).to be_empty
    assert_select "details[open] .alert-danger", text: /add up to more than the monthly budget/
  end

  it "re-renders the form with the rejected category amount" do
    patch budget_finance_path(month: "2026-10"), headers: turbo_stream,
      params: { budget: { amount: "30000", categories: { "Food" => "abc" } } }

    expect(response).to have_http_status(:unprocessable_content)
    assert_select "input[name='budget[categories][Food]'][value='abc']"
  end

  it "drops nested and unknown categories" do
    patch budget_finance_path(month: "2026-10"), headers: turbo_stream,
      params: { budget: { amount: "30000",
        categories: { "Food" => { "x" => "5" }, "Rent" => [ "5" ], "Pets" => "500" } } }

    expect(user.budgets.sole.categories).to eq({})
  end

  it "ignores other users' budgets" do
    create(:budget, amount: 99_999)

    get finance_path

    assert_select "[aria-labelledby=budget-title]", text: /No budget for October yet/
  end
end
