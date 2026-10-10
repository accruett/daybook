require "rails_helper"

RSpec.describe "Finance", type: :request do
  include ActiveSupport::Testing::TimeHelpers

  let(:user) { create(:user) }

  around { |example| travel_to(Time.zone.local(2026, 10, 9, 18)) { example.run } }

  it "redirects guests to sign in" do
    get finance_path

    expect(response).to redirect_to(new_session_path)
  end

  it "offers to start tracking when finance is off" do
    sign_in(user)

    get finance_path

    expect(response).to have_http_status(:ok)
    expect(response.body).to include("Finance is off", "Start tracking finances")
  end

  context "when finance is on" do
    let(:expense) do
      create(:tracker_subscription, user: user, tracker: create(:tracker, :finance,
        key: "expense", name: "Expense"))
    end

    before { sign_in(user) }

    it "shows an empty month" do
      expense

      get finance_path

      expect(response.body).to include(
        "October 2026", "Income · October 2026", "Nothing logged yet"
      )
    end

    it "shows the month's entries and totals" do
      build(:entry, tracker_subscription: expense, data: { amount: 123_456 })
        .save!(validate: false)

      get finance_path(tab: "expense")

      expect(response.body).to include("₹1,23,456", "Expenses · October 2026")
    end

    it "falls back to the current month for a bad month" do
      expense

      get finance_path(month: "nope")

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("October 2026")
    end

    it "shows an earlier month" do
      expense

      get finance_path(month: "2026-08")

      expect(response.body).to include("August 2026")
    end
  end
end
