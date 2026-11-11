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
    let!(:trackers) do
      %w[ income expense investment ].map { |key| create(:tracker, :finance, key:) }
    end
    let(:expense) { user.tracker_subscriptions.find_by!(tracker: trackers.second) }

    before do
      Finance::Enable.call(user:)
      sign_in(user)
    end

    it "shows an empty month" do
      get finance_path

      expect(response.body).to include(
        "October 2026", "Expenses · October 2026", "Nothing logged yet"
      )
      assert_select "[data-agent-text]", count: 0
    end

    it "opens on the Expenses tab, with the Income tab linking to its own list" do
      get finance_path

      assert_select "a.db-chip-tab-link[aria-current=page][href=?]", "/finance?month=2026-10"
      assert_select "a.db-chip-tab-link[href=?]", "/finance?month=2026-10&tab=income"

      get finance_path(month: "2026-10", tab: "income")

      expect(response.body).to include("Income · October 2026")
    end

    it "shows the summary beside the tabs and entries, like the Habits page" do
      get finance_path

      assert_select ".row > .col-lg-6", count: 2
      assert_select ".col-lg-6:first-child > section[aria-label='Month summary']"
      assert_select ".col-lg-6:last-child > .db-card .card-header .db-chip-tabs"
    end

    it "shows the month's totals as four cards, two to a row, in one tinted card" do
      get finance_path

      assert_select ".db-card-tint[aria-label='Month summary'] .col-6 > .db-card .db-stat-label",
        count: 4
      assert_select "[aria-label='Month summary'] .row ~ .db-legend"
    end

    it "links the income, spent and invested totals to their entry forms" do
      get finance_path

      trackers.each do |tracker|
        assert_select "[aria-label='Month summary'] .db-card-tile " \
          "a.stretched-link[data-turbo-frame='entry_modal'][href=?]",
          new_entry_path(tracker_id: tracker.id, date: "2026-10-09")
      end
      assert_select "[aria-label='Month summary'] .db-card-tile a", count: 3
    end

    it "offers the tab's suggestion to Accru AI when the tab is empty" do
      user.update!(ai_provider: "anthropic")
      trackers.second.update!(suggestion: "Spent ₹450 on lunch")

      get finance_path(tab: "expense")

      assert_select "button[data-agent-text=?]", "Spent ₹450 on lunch"
    end

    it "shows the month's entries and totals" do
      build(:entry, tracker_subscription: expense, data: { amount: 123_456 })
        .save!(validate: false)

      get finance_path(tab: "expense")

      expect(response.body).to include("Expenses · October 2026")
      assert_select ".db-list .list-group-item .db-tile-value", text: "₹1,23,456"
    end

    it "opens each entry in the entry modal, with a menu to view, edit or delete it" do
      entry = build(:entry, tracker_subscription: expense, data: { amount: 450 })
      entry.save!(validate: false)

      get finance_path(tab: "expense")

      assert_select ".db-list .list-group-item" do
        assert_select "a.db-tile-link[href=?][data-turbo-frame=entry_modal]",
          entry_path(entry)
        assert_select ".dropdown-menu a[href=?]", entry_path(entry), text: /View/
        assert_select ".dropdown-menu a[href=?]", edit_entry_path(entry), text: /Edit/
        assert_select ".dropdown-menu form[action=?] button", entry_path(entry), text: /Delete/
      end
    end

    it "falls back to the current month for a bad month" do
      get finance_path(month: "nope")

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("October 2026")
    end

    it "shows an earlier month" do
      get finance_path(month: "2026-08")

      expect(response.body).to include("August 2026")
    end

    it "pages between months, with no next month from the current one" do
      get finance_path

      assert_select ".pager a[aria-label='Previous month'][href=?]",
        "/finance?month=2026-09"
      assert_select ".pager .is-disabled[aria-label='Next month']"
      assert_select ".pager-label .d-sm-inline", text: "October 2026"
      assert_select ".pager-label .d-sm-none", text: "Oct 2026"

      get finance_path(month: "2026-08", tab: "income")

      assert_select ".pager a[aria-label='Next month'][href=?]",
        "/finance?month=2026-09&tab=income"
    end

    it "adds an entry for the current tab today, in the entry modal" do
      get finance_path(tab: "expense")

      assert_select "a[data-turbo-frame=entry_modal][href=?]",
        new_entry_path(tracker_id: trackers.second.id, date: "2026-10-09"), text: /Add entry/
      assert_select "#entry-modal turbo-frame#entry_modal"
    end

    it "adds an entry of any type from its tab, whichever tab is open" do
      get finance_path(tab: "expense")

      assert_select ".db-chip-tab.is-current .db-chip-tab-link", text: /Expenses/
      assert_select ".db-chip-tab .db-badge", text: /0\s+entries/, count: 3
      trackers.each do |tracker|
        assert_select ".db-chip-tab a.btn[data-turbo-frame=entry_modal][href=?]",
          new_entry_path(tracker_id: tracker.id, date: "2026-10-09")
      end
    end

    it "adds an entry on the last day of an earlier month" do
      get finance_path(month: "2026-08")

      assert_select "a[data-turbo-frame=entry_modal][href=?]",
        new_entry_path(tracker_id: trackers.first.id, date: "2026-08-31")
    end
  end
end
