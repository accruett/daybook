require "rails_helper"

RSpec.describe "Dashboard", type: :request do
  include ActiveSupport::Testing::TimeHelpers

  let(:user) { create(:user) }

  around { |example| travel_to(Time.zone.local(2026, 10, 8, 18)) { example.run } }

  describe "for guests" do
    it "shows the landing page with links to sign in and sign up" do
      get root_path

      expect(response).to have_http_status(:ok)
      assert_select "meta[name=daybook-layout][content=marketing]"
      assert_select "h1", "Tap it in, or just say it."
      assert_select "a[href=?]", new_session_path, text: "Sign in"
      assert_select "a[href=?]", new_registration_path, text: "Create an account"
    end

    it "describes Daybook by Accruett for search and link previews" do
      get root_path

      assert_select "link[rel=canonical][href=?]", root_url
      assert_select "meta[property='og:site_name'][content=?]", "Daybook by Accruett"
      assert_select "meta[property='og:description'][content=?]",
        "Every day, accounted for. A daily log for habits and finance."
      assert_select "meta[name=description][content=?]",
        "Every day, accounted for. Daybook by Accruett is a daily log for habits and finance."
    end

    it "follows the system theme when no theme is saved" do
      get root_path

      assert_select "html[data-theme-choice=system]:not([data-bs-theme])"
      assert_select "meta[name=theme-color][media=?]", "(prefers-color-scheme: dark)"
    end

    it "renders the theme saved in the cookie" do
      cookies[:theme] = "dark"

      get root_path

      assert_select "html[data-theme-choice=dark][data-bs-theme=dark]"
      assert_select "meta[name=theme-color][content='#0d1317'][media=all]"
    end

    it "shows the connector URL for this host" do
      get root_path

      assert_select "code", "http://www.example.com/mcp"
    end

    it "previews the month with the Finance summary" do
      get root_path

      assert_select "[aria-label='Month summary'] .db-stat-value", text: "₹23,110"
    end

    it "keeps the sample cards out of the page's heading outline" do
      get root_path

      assert_select "h2", text: "Habits", count: 0
      assert_select "h2", text: "This week", count: 0
      assert_select ".landing-result .card-title", "Thursday, 8 Oct"
      assert_select "h2#lands-title"
    end
  end

  it "asks a user without trackers to choose some" do
    sign_in(user)

    get root_path

    expect(response.body).to include("Choose habits to track")
    assert_select "a[href=?]", trackers_path, text: "Choose habits"
    assert_select "a", text: /Edit habits/, count: 0
  end

  it "shows Habits, Finance and Chats in the nav" do
    sign_in(user)

    get root_path

    assert_select ".app-nav .nav-link[aria-current=page]", text: "Habits"
    assert_select ".app-nav .nav-link[href=?]", finance_path, text: "Finance"
    assert_select ".app-nav .nav-link[href=?]", chats_path, text: "Chats"
    assert_select ".app-nav .nav-link", count: 3
  end

  describe "theme" do
    before { sign_in(user) }

    it "follows the system theme until the user picks one" do
      get root_path

      assert_select "html[data-theme-choice=system]:not([data-bs-theme])"
      assert_select "meta[name=theme-color][media=?]", "(prefers-color-scheme: light)"
      assert_select "meta[name=theme-color][media=?]", "(prefers-color-scheme: dark)"
      assert_select ".theme-option[aria-checked=true]", text: "System"
    end

    it "renders the theme saved in the cookie" do
      cookies[:theme] = "dark"

      get root_path

      assert_select "html[data-theme-choice=dark][data-bs-theme=dark]"
      assert_select "meta[name=theme-color][content='#0d1317'][media=all]"
      assert_select "meta[name=theme-color][content='#ecf1f4'][media='not all']"
      assert_select ".theme-option[aria-checked=true]", text: "Dark"
    end

    it "ignores an unknown theme" do
      cookies[:theme] = "neon"

      get root_path

      assert_select "html[data-theme-choice=system]"
    end
  end

  it "asks a user with only money trackers to choose habits" do
    create(:tracker_subscription, user: user, tracker: create(:tracker, :finance))
    sign_in(user)

    get root_path

    expect(response.body).to include("Choose habits to track", "Pick the habits")
  end

  context "with active habit trackers" do
    before do
      create(:tracker_subscription, user: user, tracker: create(:tracker, name: "Sleep"),
        started_on: Date.new(2026, 9, 1))
      sign_in(user)
    end

    it "shows the week pager and a link to edit habits in the page head" do
      get root_path

      assert_select "h1", "Habits"
      assert_select ".page-head .pager .pager-label", "5–11 Oct"
      assert_select ".page-head a[href=?][aria-label=?]", trackers_path, "Subscribe"
      assert_select ".db-card .pager", count: 0
      expect(response.body).to include("Sleep, Tue 6 Oct: missed")
      expect(response.body).not_to include("Choose habits to track")
    end

    it "shows an earlier week" do
      get root_path(week: "2026-09-28")

      expect(response.body).to include("28 Sep – 4 Oct")
      expect(response.body).to include(root_path(week: "2026-10-05"))
    end

    it "pages between weeks, with no next week from the current one" do
      get root_path

      assert_select ".pager a[aria-label='Previous week'][href=?]", "/?week=2026-09-28"
      assert_select ".pager .is-disabled[aria-label='Next week']"
      assert_select ".pager-label", text: "5–11 Oct"
    end

    it "links today's cell and earlier cells to the entry modal" do
      get root_path

      expect(response.body).to include('id="entry-modal"', 'id="entry_modal"')
      tracker_id = user.tracker_subscriptions.first.tracker_id
      expect(response.body)
        .to include(new_entry_path(tracker_id: tracker_id, date: "2026-10-08").gsub("&", "&amp;"))
      expect(response.body)
        .to include(new_entry_path(tracker_id: tracker_id, date: "2026-10-06").gsub("&", "&amp;"))
      expect(response.body).to include("bi-plus", "Sleep, Tue 6 Oct: missed. Add an entry")
      expect(response.body).not_to include("date=2026-10-09")
    end

    it "lists the week's entries by day, newest first, with view, edit and delete" do
      subscription = user.tracker_subscriptions.first
      entry = create(:entry, tracker_subscription: subscription, data: { duration: 95 })
      create(:entry, tracker_subscription: subscription, logged_on: Date.new(2026, 10, 6))

      get root_path

      assert_select ".db-group-title", count: 2 do |titles|
        expect(titles.map { it.text.squish }).to eq([ "Thursday 8 Oct", "Tuesday 6 Oct" ])
      end
      assert_select ".db-group:first-of-type .db-card-tile .db-tile-value",
        text: "1h 35m"
      assert_select "a[href=?][data-turbo-frame=entry_modal]", entry_path(entry), text: /View/
      assert_select "a[href=?][data-turbo-frame=entry_modal]", edit_entry_path(entry)
      assert_select "form[action=?][data-turbo-confirm] button", entry_path(entry), text: /Delete/
    end

    it "says when nothing was logged in the week" do
      get root_path

      assert_select ".db-card-outline", text: /Nothing logged this week./
      assert_select "[data-agent-text]", count: 0
    end

    it "offers a tracker's suggestion to Tell Daybook when nothing was logged" do
      user.update!(ai_provider: "anthropic")
      user.tracker_subscriptions.first.tracker.update!(suggestion: "Slept from 11 pm to 7 am")

      get root_path

      assert_select "button[data-bs-target='#agent-panel'][data-agent-text=?]",
        "Slept from 11 pm to 7 am", text: /Try “Slept from 11 pm to 7 am”/
    end

    it "falls back to this week for an invalid week" do
      get root_path(week: "not-a-date")

      expect(response).to have_http_status(:ok)
      assert_select ".pager-label", "5–11 Oct"
    end
  end
end
