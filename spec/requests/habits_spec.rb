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

      assert_select ".marketing-sources > figure.marketing-source", 3
      captions = css_select(".marketing-sources figcaption b").map(&:text)
      expect(captions).to eq([ "Accru AI", "Your AI app", "Entry form" ])
      assert_select ".marketing-daybook figure.marketing-page", 2
      assert_select ".marketing-stage.d-lg-grid figure .marketing-screen[inert]", 5
    end

    it "shows the three ways to log as slides on small screens" do
      get root_path

      expect(css_select(".marketing-turns button").map(&:text))
        .to eq([ "Accru AI", "Your AI app", "Entry form" ])
      assert_select ".marketing-slides.d-lg-none .carousel-item", 3
      assert_select ".carousel-item figure.marketing-source", 3
      assert_select ".carousel-item figure.marketing-page", 3
      assert_select ".carousel-item svg.marketing-slide-arrow[aria-hidden=true]", 3
      assert_select ".marketing-slide-nav button[aria-label='Previous slide'][data-bs-slide=prev]"
      assert_select ".marketing-slide-nav button[aria-label='Next slide'][data-bs-slide=next]"
      assert_select ".marketing-slide-nav .marketing-turns button", 3
    end

    it "offers one sign-up link above the hero, leading to the email or no-email choice" do
      get root_path

      assert_select ".marketing-signup" do
        assert_select "a", 1
        assert_select "a.marketing-noemail[href=?]", new_registration_path do
          assert_select ".marketing-noemail-tag", "Email / No email"
          assert_select ".marketing-noemail-go", "Create account"
        end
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
      expect(css_select(".is-habits .marketing-tile .db-tile-title").map(&:text))
        .to eq([ "Deep work", "Sleep" ])
      expect(css_select(".is-finance .marketing-tile .db-tile-title").map(&:text))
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

    it "ends with the same sign-up link as the hero" do
      get root_path

      assert_select ".marketing-cta .marketing-cta-signup" do
        assert_select "a", 1
        assert_select "a[href=?]", new_registration_path, text: "Email / No email Create account"
      end
    end

    it "answers 406 to a request for anything but HTML" do
      get root_path, headers: { "Accept" => "application/json" }

      expect(response).to have_http_status(:not_acceptable)
    end
  end

  it "asks a user without trackers to choose some" do
    user.update!(getting_started: { skipped_at: Time.current })
    sign_in(user)

    get root_path

    expect(response.body).to include("Choose habits to track")
    assert_select "a[href=?]", trackers_path, text: "Choose habits"
    assert_select "a", text: /Edit habits/, count: 0
  end

  describe "getting started" do
    it "shows a new user the checklist instead of the empty state" do
      sign_in(user)

      get root_path

      assert_select "#getting-started-title", "Get started with Daybook"
      assert_select ".db-checklist-item", count: 6
      assert_select ".db-checklist-item[aria-current=step] a.btn-primary[href=?]",
        trackers_path, text: "Choose habits"
      assert_select "a", text: "Log an entry", count: 0
      expect(response.body).to include("Choose your habits first.")
      expect(response.body).not_to include("Choose habits to track")
    end

    it "links the entry step to today's entry for the first habit" do
      subscription = create(:tracker_subscription, user:, tracker: create(:tracker, name: "Sleep"),
        started_on: Date.new(2026, 9, 1))
      sign_in(user)

      get root_path

      assert_select ".db-checklist-item[aria-current=step] a[href=?][data-turbo-frame=entry_modal]",
        new_entry_path(tracker_id: subscription.tracker_id, date: "2026-10-08"),
        text: "Log an entry"
    end

    it "says the user is set up once a habit has an entry" do
      subscription = create(:tracker_subscription, user:, started_on: Date.new(2026, 9, 1))
      create(:entry, tracker_subscription: subscription)
      sign_in(user)

      get root_path

      assert_select "#getting-started-title", "You're set up"
      assert_select ".db-checklist-item.is-done", count: 2
    end

    it "skips getting started for good, without a toast" do
      sign_in(user)

      get root_path
      assert_select "form[action=?] button[aria-label=?]", skip_getting_started_path,
        "Skip getting started", text: "Skip"

      post skip_getting_started_path

      expect(response).to redirect_to(root_path)
      expect(flash).to be_empty
      expect(user.reload.getting_started["skipped_at"]).to be_present

      get root_path

      assert_select "#getting-started-title", count: 0
      expect(response.body).to include("Choose habits to track")
    end

    it "skips one step and keeps the rest" do
      sign_in(user)

      post skip_getting_started_step_path("agent")

      expect(response).to redirect_to(root_path)
      expect(flash).to be_empty
      expect(user.reload.getting_started).to eq("skipped_steps" => %w[agent])

      get root_path

      assert_select ".db-checklist-item.is-skipped", count: 1, text: /Try Accru AI.*Skipped/m
      assert_select "#getting-started-title", "Get started with Daybook"
    end

    it "keeps a skipped step's link so the user can still do it" do
      user.update!(getting_started: { skipped_steps: %w[habits] })
      sign_in(user)

      get root_path

      assert_select ".db-checklist-item.is-skipped", text: /Skipped/ do
        assert_select "a[href=?]", trackers_path, text: "Choose habits"
        assert_select "form[action=?]", skip_getting_started_step_path("habits"), count: 0
      end
    end

    it "doesn't count a finance entry as the first habit entry" do
      subscription = create(:tracker_subscription, user:, tracker: create(:tracker, :finance))
      create(:entry, tracker_subscription: subscription, data: { amount: 250 })
      sign_in(user)

      get root_path

      assert_select ".db-checklist-item.is-done", count: 1, text: /Turn on Finance/
    end

    it "isn't shown on an earlier week" do
      create(:tracker_subscription, user:, started_on: Date.new(2026, 9, 1))
      sign_in(user)

      get root_path(week: "2026-09-28")

      assert_select "#getting-started-title", count: 0
    end

    it "offers Skip on every step still to do" do
      sign_in(user)

      get root_path

      %w[habits entry finance agent connect].each do |step|
        assert_select "form[action=?] button", skip_getting_started_step_path(step), text: "Skip"
      end
    end

    it "answers 404 to skipping a step that doesn't exist" do
      sign_in(user)

      post skip_getting_started_step_path("profile")

      expect(response).to have_http_status(:not_found)
      expect(user.reload.getting_started).to eq({})
    end

    it "sends a guest who tries to skip it to sign in" do
      post skip_getting_started_path

      expect(response).to redirect_to(new_session_path)
    end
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
    user.update!(getting_started: { skipped_at: Time.current })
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
      assert_select ".db-card-group:first-of-type", text: /1 entry/ do
        assert_select ".db-list .list-group-item .db-tile-value", text: "1h 35m"
      end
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

    it "shows the week's average sleep and meals under the grid" do
      sleep = user.tracker_subscriptions.first
      sleep.tracker.update!(key: "sleep", fields: [
        { key: "slept_at", label: "Went to bed", type: "datetime", required: true },
        { key: "woke_at", label: "Woke up", type: "datetime", required: true },
        { key: "quality", label: "Sleep quality", type: "choice",
          options: %w[ Poor Okay Good Great ] }
      ])
      create(:entry, tracker_subscription: sleep, logged_on: Date.new(2026, 10, 6), data: {
        slept_at: "2026-10-05T23:00:00+05:30", woke_at: "2026-10-06T06:30:00+05:30",
        quality: "Good"
      })
      create(:entry, tracker_subscription: sleep, logged_on: Date.new(2026, 9, 29), data: {
        slept_at: "2026-09-28T23:00:00+05:30", woke_at: "2026-09-29T06:00:00+05:30"
      })

      get root_path

      assert_select "section[aria-label='Sleep this week']" do
        assert_select ".db-stat-value", text: "7h 30m"
        assert_select ".db-meta", text: /30m vs last week/
        assert_select ".db-stat-value", text: "Good"
        assert_select ".db-meta", text: "1 night logged"
      end
      assert_select "section[aria-label='Meals this week']", count: 0
    end

    it "shows no report when nothing was logged in the week" do
      get root_path

      assert_select "section[aria-label='Sleep this week']", count: 0
    end

    it "falls back to this week for an invalid week" do
      get root_path(week: "not-a-date")

      expect(response).to have_http_status(:ok)
      assert_select ".pager-label", "5–11 Oct"
    end
  end
end
