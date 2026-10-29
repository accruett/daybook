require "rails_helper"

RSpec.describe "Habits", type: :request do
  include ActiveSupport::Testing::TimeHelpers

  let(:user) { create(:user) }

  around { |example| travel_to(Time.zone.local(2026, 10, 8, 18)) { example.run } }

  describe "for guests" do
    it "shows the marketing page with links to sign in and sign up" do
      get root_path

      expect(response).to have_http_status(:ok)
      assert_select "meta[name=daybook-layout][content=marketing]"
      assert_select "h1.visually-hidden", "Daybook by Accruett"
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

    it "shows the three ways to log landing in Habits and Finance" do
      get root_path

      assert_select "figure.marketing-source", 3
      captions = css_select("figure.marketing-source figcaption b").map(&:text)
      expect(captions).to eq([ "Accru AI", "Your AI app", "Entry form" ])
      assert_select ".marketing-daybook figure.marketing-page", 2
      assert_select "figure .marketing-screen[inert]", 5
    end

    it "lets the three ways to log take turns above Daybook on small screens" do
      get root_path

      expect(css_select(".marketing-turns[aria-hidden=true] span").map(&:text))
        .to eq([ "Accru AI", "Your AI app", "Entry form" ])
      assert_select ".marketing-sources > figure.marketing-source", 3
      assert_select ".marketing-sources > svg.marketing-drop[aria-hidden=true]"
      assert_select ".is-agent .marketing-grow", 4
    end

    it "offers both ways to sign up above the hero, no email first" do
      get root_path

      assert_select ".marketing-signup" do
        assert_select ".marketing-noemail a[href='#no-email']", "No email"
        assert_select ".marketing-noemail a[href=?]", new_no_email_registration_path,
          text: "Sign up with just a username"
        assert_select "a[href=?]", new_email_registration_path, text: "Sign up with email"
      end
      assert_select "p.marketing-tagline", "Every day, accounted for."
      assert_select "p.marketing-descriptor", "A daily log for habits and finance."
    end

    it "loops the hero and renders its finished state for when nothing plays" do
      get root_path

      assert_select ".marketing-stage.is-playing[data-controller=loop]"
      expect(css_select("[aria-label='Month summary'] .db-stat-value").map(&:text))
        .to include("₹41,250", "₹41,890", "₹42,340")
      assert_select ".marketing-swap-to.marketing-at-179 > [aria-label='Month summary'] " \
        ".db-stat-value", "₹42,340"
      expect(css_select(".is-habits .marketing-tile .fw-bold").map(&:text))
        .to eq([ "Deep work", "Sleep" ])
      expect(css_select(".is-finance .marketing-tile .fw-bold").map(&:text))
        .to eq([ "Food", "Groceries" ])
      assert_select ".is-agent .agent-chip", text: /Expense · ₹450 · Food/
      assert_select ".is-agent .marketing-link-arrow", 2
    end

    it "previews the month with the Finance summary" do
      get root_path

      assert_select "[aria-label='Month summary'] .db-stat-value", text: "₹22,660"
    end

    it "keeps the sample cards out of the page's heading outline" do
      get root_path

      assert_select %w[ h1 h2 h3 h4 h5 h6 ].map { ".marketing-stage #{it}" }.join(", "), count: 0
    end

    it "plays the things you can ask, ending on the entries they log or change" do
      get root_path

      assert_select ".marketing-asks.is-playing[data-controller=loop] > li", 3
      expect(css_select(".marketing-asks .marketing-land .fw-bold").map(&:text))
        .to eq(%w[ Sleep Expense Expense ])
      assert_select ".marketing-asks > li:nth-child(3) .db-badge-accent", "Changed"
      assert_select ".marketing-asks > li:nth-child(3) .db-tile-value s", "₹450"
    end

    it "shows the built-in trackers, habits first, then a sample week, month and budget" do
      create(:tracker, :finance, key: "income", name: "Income", position: 0)
      create(:tracker, key: "workout", name: "Workout", position: 1)
      create(:tracker, key: "sleep", name: "Sleep", position: 0)
      create(:tracker, :custom, name: "Mine")

      get root_path

      expect(css_select(".marketing-pills[aria-label='Trackers you can switch on'] li")
        .map { it.text.strip }).to eq(%w[ Sleep Workout Income ])
      assert_select ".marketing-lands figure .week-table"
      assert_select ".marketing-lands [aria-label='Month summary']"
      assert_select ".marketing-lands figure[aria-label^='Example budget'] .progress-bar", 4
    end

    it "explains the no-email account with a sample recovery sheet" do
      get root_path

      assert_select "section#no-email" do
        assert_select "h2", "No email? No problem."
        assert_select "a[href=?]", new_no_email_registration_path
        assert_select "figure .recovery-sheet .recovery-sheet-code", 10
      end
    end

    it "shows how to add each optional AI, with the connector URL for this host" do
      get root_path

      assert_select ".marketing-steps > li", 3
      assert_select ".marketing-fab", text: "Ask Accru AI", count: 2
      assert_select "code", "http://www.example.com/mcp"
    end

    it "ends with the same two ways to sign up as the hero" do
      get root_path

      assert_select ".marketing-cta .marketing-cta-signup" do
        assert_select "a[href=?]", new_no_email_registration_path
        assert_select "a[href=?]", new_email_registration_path
      end
    end

    it "answers 406 to a request for anything but HTML" do
      get root_path, headers: { "Accept" => "application/json" }

      expect(response).to have_http_status(:not_acceptable)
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
      assert_select ".pager", count: 1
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

    it "offers a tracker's suggestion to Accru AI when nothing was logged" do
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
