# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Setup & commands

- `make setup` — bundle install, start Postgres via `docker compose`, `db:prepare`. Postgres runs in Docker on **port 5434** (not 5432); override with `DB_HOST`/`DB_PORT`/`DB_USERNAME`/`DB_PASSWORD`.
- `bin/dev` — run the server.
- `bin/ci` — full local check: rubocop, `haml-lint app/views`, bundler-audit, importmap audit, brakeman, then specs.
- `bundle exec rspec` / `bundle exec rspec spec/models/user_spec.rb:12` — tests (RSpec + FactoryBot + Faker + shoulda-matchers; no Minitest).
- Spec type inference is off: always pass `type: :request` / `type: :model` explicitly. Request specs get a `sign_in(user)` helper from `spec/support/authentication_helpers.rb` (factory password is `"password"`).

## Architecture

- This app serves two clients: the HAML web UI and a JSON API for an upcoming React Native mobile app.
- Business logic lives in `app/services/<Domain>/<Verb>.rb` (e.g. `Entries::Create`), called with `.call`. Web and API controllers stay thin and call the same services — never duplicate logic between them.

## Domain: trackers

- `Tracker` is a thing a user can log (Deep work, Sleep, Workout…). `user_id` is null for the
  built-in catalogue and set for a user-made tracker; use `Tracker.available_to(user)` to scope.
  `section` is `habit` (the Habits page) or `finance` (the Finance page).
- A tracker's `fields` jsonb defines what an entry captures: a list of
  `{ key, label, type, required, options }`, checked by `TrackerFieldsValidator` (types:
  duration, time, datetime, number, money, text, choice). Entries will store values under each
  field `key`, so **never rename a field key** once entries exist.
- The built-in catalogue lives in `db/seeds/trackers.rb` (loaded from `db/seeds.rb`), grouped by
  section; it is idempotent, matching on `key`, and `position` counts within a section. Add or
  change built-in trackers there. Built-in habits are for a general, screen-heavy audience, not
  one person's routine, and each requires only the value people naturally say (usually
  duration; Sleep needs bed and wake times) so one sentence to an AI can log it. Each built-in
  also has a `suggestion`, a sentence that gives every required value ("Spent ₹450 on lunch"),
  keep it in step when a tracker's required fields change (user-made trackers have none). It
  shows only while `user.agent_on?`: as "Try one" chips in the Accru AI panel, as an
  `agents/try` button (opens the panel pre-filled, through the offcanvas `relatedTarget`) in
  the empty Entries card and an empty Finance tab, and as a "Say …" line on Subscribe habits cards.
  Settings → Accru AI lists them even while it's off, since that's where people opt in. Not on the
  week grid: that's for logging by hand.
- Choice options are stored as their display labels (`"Gym"`, `"Mutual fund"`), so like field
  keys **never rename an option** once entries exist.
- Finance trackers (Income, Expense, Investment) are for managing monthly finances; amounts use
  the `money` field type (currency is app-wide ₹, no per-field unit). Budgets key off Expense
  `category`, whose options are `Budget::CATEGORIES` (the seed uses it), so keep them stable.
- A `Budget` is a user's plan for one month (`month` is the 1st; one per user per month):
  `amount` plus optional `categories` jsonb, `{ "Food" => 8000 }`, keyed by Expense category
  options and adding up to at most `amount`. Every month has its own row:
  `Finance::CopyBudget` returns the month's row and, for the current month only, copies the
  latest earlier row (`user.budgets.as_of(month)`) when there's none, so a budget carries
  forward, browsing past months writes nothing, and saving a month never changes another (no
  cron; months nobody opens while current get no row). The one-per-month rule is the unique
  index alone (no uniqueness validation), so a lost insert race raises `RecordNotUnique`,
  which `CopyBudget` handles with `create_or_find_by!` and `SetBudget` by saving the found
  row once. The form permits only `Budget::CATEGORIES` keys with plain values. It's not a tracker or an entry, and every
  expense counts against it. `Finance::SetBudget` saves the month's row from form input,
  keeping `categories` when they're not given;
  `Finance::BudgetStatus.call(budget:, month:)` (`month` is the `Finance::Month` Hash, so it
  reuses its expense entries) is the read model, `nil` when `budget` is nil, else
  `amount`, `spent`, `left`, `days_left` and
  `per_day` (current month only) and `categories` (`{ category:, budget:, spent:, left: }`,
  most used first). The card (`finance/_budget`, its own card) follows the summary and an
  `%hr` in the left `.col-lg-6`; Edit opens `FinanceController#budget` in the entry modal and
  `#update_budget` answers like entries. Both answer 404 while Finance is off.
- Finance is opt-in and all-or-nothing: `Finance::Enable` / `Finance::Disable` switch all finance
  trackers on/off together (`user.finance_on?`), from the Finance page itself. There is no
  per-tracker switch for them — Subscribe habits (`/trackers`) and
  `Trackers::SubscriptionsController` handle habits only.
- `Finance::Month.call` is the read model for the Finance page and returns a plain Hash:
  `date`, `current`, `income`, `expense`, `investment` (each `{ entries:, total: }`, from
  `user.entries.finance`, including switched-off trackers) and `left_over`. Future months clamp
  to the current one. Its head is one line at every width like Habits' (`.page-head-inline`;
  on phones the month pager, a `.pager-sm`, shows "Oct 2026" and Add entry is icon-only).
  Like the Habits page (week | Entries), the page under its head is two
  `.col-lg-6` columns in a `.row.g-4`: the summary, then the tabs and their entries. "Add entry" in the page head and the `+` beside each tab's name open
  the entry modal for that tab's tracker, defaulting to today in the current month or the last
  day of an earlier one (`finance_entry_date`). Like the Habits page's Entries, each entry
  tile opens View in the entry modal and has the `entries/_actions` `⋯` menu.
- Finance stays at exactly three trackers, matching the left-over formula
  (income − spent − invested). New needs become new choice options, not new trackers; transfers,
  loans taken and investment redemptions are deliberately out of scope.
- `TrackerSubscription` is a user switching a tracker on. Switching off sets `active: false` —
  never delete the row. Go through `Trackers::Subscribe` / `Trackers::Unsubscribe`; re-subscribing
  resets `started_on` to today so the days it was off don't count as missed.
- `Habits::Week.call` is the read model for the Habits page (`habits#show`) and returns a
  plain Hash: `days`, `today`, `current`, `previous_week`, `next_week`, `trackers`, each
  with `tracker`, `logged`, `counted` and `days` (`{ date, state, loggable }`), and `entries`,
  the shown week's entries grouped by `logged_on` (newest day and entry first). Day states are
  `:logged`, `:missed`, `:today`, `:future`, `:before_start`. It loads every tracker's entries
  in one query; views use `week[:today]` rather than `Date.current` so they agree with the day
  states.
- The Habits page is, top to bottom: the "Habits" title, the week pager and Subscribe
  (`.page-head.page-head-toolbar.page-head-inline`: one line at every width; on phones Subscribe
  is icon-only, named by its `aria-label`); the week grid
  (no card header or pager; it fits a phone by wrapping tracker names, so don't give it a
  min-width); and an "Entries" section listing `week[:entries]` by day,
  each entry with a `⋯` menu (`entries/_actions`: View, Edit, Delete). Logging is through the
  grid's cells; there's no separate day's-log card.
- Records (Habits entries, Finance entries, Chats) are separate tiles inside a
  `.card.db-card-outline` (bordered, no background, its heading inside; Chats has one per day,
  Habits a `.db-group` per day under a `.db-group-title`), not rows in one card: a
  `ul.list-unstyled.d-grid.gap-2` of `li.card.db-card.db-card-tile` > `.card-body.db-tile-row`
  (icon or `.db-tile-date`, name, other values as `.badge.db-badge`s, the main value as
  `.db-tile-value` on the right); the clickable part is `.db-tile-link`.
  `entry_parts(entry, tracker)` gives an entry's values with the main one first (so a tracker's
  first field should be the value people say); `entry_summary` joins them for chips.

## Domain: entries

- `Entry` belongs to a `TrackerSubscription` (user > subscription > entries), not to user +
  tracker; reach them via `entry.user` / `entry.tracker` and `user.entries` (has_many through).
  Many entries per tracker per day are allowed.
- `source` records where an entry was created: `web`, `mcp` (a connected AI app) or `agent`
  (Accru AI); entries from before it existed are `web`. `Entries::Create` requires it and
  `Entries::Update` never changes it. A new client (the mobile API) adds its own value.
  `source_id` is the id of what created it within that source: the `AgentRequest` for `agent`
  (`agent_request.entries`), null otherwise for now. Like `source`, it never changes.
- `logged_on` is the day it counts for; a day is loggable only when
  `subscription.loggable_on?(date)`: active, and `started_on..Date.current` for habits or any
  day up to today for finance (back-dating ignores `started_on`). Checked on create, not on edit.
- `data` jsonb holds values under each tracker field `key`, in canonical form: duration =
  integer minutes, time = `"HH:MM"`, datetime = ISO8601 with offset, number = numeric,
  money = numeric above 0 with at most 2 decimals, text ≤ 500 chars, choice = one of `options`. `EntryDataValidator` enforces it; errors land on
  `:"data.<key>"`.
- `entries#show` (View) and `#edit` open in the entry modal; `#destroy` deletes the entry
  (after a `turbo_confirm`) and answers like create/update with a toast and a refresh.
- Go through `Entries::Create` / `Entries::Update`; both run `Entries::CastData`, which turns
  form input (duration `{hours, minutes}`, `datetime-local`, numeric strings) into canonical values
  and passes canonical values through unchanged, so the API can reuse the services.
- `note` is at most 300 characters. Accru AI puts anything the user said about an entry that
  no field holds into it, word for word.
- `Entries::Update` only touches what it's given: `note` is left alone when omitted, and data keys
  that aren't submitted keep their stored value (a submitted blank clears the key). `logged_on`
  can't change after create. Datetimes must carry a UTC offset.

## Web (HTML)

- Hotwire minimal: Turbo Drive default. Add Frames/Streams/Stimulus only when asked.
- Main nav is Habits · Finance · Chats (`layouts/application/_nav_links`), shown in the navbar
  from `sm` up and as a floating pill tab bar (`.app-tabbar`, on `--db-surface-2` with an accent
  border; the active tab is a solid accent pill) on phones. Finance and Chats always show, even
  when off (Chats then links to Settings → Accru AI). Each section owns its logging, review and on/off
  controls (Subscribe habits is reached from the Habits page head, Finance turns on/off on its own
  page), so don't add a tab for setup.
- Don't use "Today" as a page, nav or card label: the home page is Habits (`habits#show`) and
  the day's log card is titled with the date.
  Account links (Settings, Privacy policy, Terms of use, Sign out) live in the navbar's account
  dropdown (the user's name, an icon on phones). New account-level pages become Settings tabs,
  not dropdown items.
- Entry modal (the one exception so far): the Habits and Finance pages render
  `shared/entry_modal`, a Bootstrap `#entry-modal` around `turbo_frame_tag "entry_modal"`
  (pages using it also set `turbo_refreshes_with(method: :replace, scroll: :preserve)`). New
  finance entries get an "Add entry" title, an Income/Expense/Investment switch (links that
  reload the frame with that tracker, keeping the date) and a date input; habits keep the date
  fixed. Links target that frame and `entry_modal_controller.js` shows the modal on frame load.
  On success `EntriesController` answers with `turbo_stream.refresh(request_id: nil)` (a refresh carrying the page's own request id is ignored
  by Turbo). Vendored Bootstrap is a UMD build: use `window.bootstrap`, not ES imports.
- Info popovers (an `i` beside a label, e.g. Today in Settings → Accru AI's Credits card) are a
  `btn-link` button with `bi-info-circle`, an `aria-label` and `data-controller="popover"`
  plus Bootstrap's `data-bs-*` options; use `bs_trigger: "focus"` so a tap opens it on phones,
  where hover tooltips don't. `popover_controller.js` creates and disposes the Bootstrap
  Popover; reuse it rather than writing tooltips.
- Page header: every page starts with `.page-head`. The nav tabs (Habits, Finance) have no back
  link: an `h1.page-title` on the left and actions in `.page-head-title` on the right. Sub-pages
  (Subscribe habits, Settings) put the back link on the left via
  `render "shared/back_link", path:, label:` ("Back to habits") and the title block on the right
  in `.page-head-title`. Use this partial for every back link; don't hand-roll one. Its icon is
  `bi-arrow-left-circle fs-2` inside the bordered `.back-link-ring` on purpose (the circle
  inside a ring is the intended look); don't swap it for a plain arrow. On phones only the ring
  shows (the label is `.back-link-label`, visually hidden there), so the back link and title
  share one line; a sub-page's subtitle then moves into an info popover beside the title
  (`.d-sm-none` button, `.page-subtitle.d-none.d-sm-block`), as on Subscribe habits.
- Prev/next paging (the week on Habits, the month on Finance) uses the `.pager` pill:
  `.pager-step` links either side of a `.pager-label`, and a disabled step is a
  `span.pager-step.is-disabled` with `aria-disabled`.
- Failed form submits render with `status: :unprocessable_content`.
- Flash in the `marketing` layout (e.g. after deleting an account) is the same inline alerts in
  a `.container` at the top of `%main` (`layouts/marketing/_flash`).
- Flash in the `auth` layout is plain inline Bootstrap alerts at the top of the auth card
  (`layouts/auth/_flash`): notice is `alert-primary` `role="status"`, anything else
  `alert-danger` `role="alert"`. No toasts on signed-out pages.
- Flash in the `application` layout shows as Bootstrap toasts via `layouts/application/_flash`
  (a `#toasts` container aligned to `.container`, `toast-container-sticky` just below the navbar
  so it never covers the nav). Each toast is `shared/_toast` (`type:`, `message:`; colour from
  `toast_class`: notices are a green-tinted `.toast-notice` with a green border and check,
  `alert`/`error` `text-bg-danger` with an exclamation icon), rendered hidden (`.fade`, no `.show`; pre-showing it makes Bootstrap's `show()`
  blink it) and faded in by `toast_controller.js` once it sits in `#toasts`; it removes itself
  from the DOM once hidden. Notices are `role="status"` and auto-hide after 3s;
  `alert`/`error` are `role="alert"` and stay until dismissed.
- Toasts stack and outlive page changes: `#toasts` is `data-turbo-permanent`, so Turbo keeps the
  live container (timers running) through navigation, refresh, morph and Back, and cached copies
  never replay. The flash renders into a hidden `#flash` holder next to it, and
  `flash_controller.js` moves each new toast into `#toasts` on the next animation frame (Turbo
  puts the permanent `#toasts` back only after Stimulus has connected the new body). Don't mark
  toasts `data-turbo-temporary` (Turbo removes those from the live page before caching).
- Every successful web action that changes the user's data sets a `notice`: `redirect_to …,
  notice:` normally; a turbo_stream response (the entry modal) instead appends the toast itself,
  `turbo_stream.append("toasts", partial: "shared/toast", locals: { type:, message: })`, so it
  doesn't depend on which request reads the flash next.
- Announcements (in-app notices to every signed-in user) are `Announcement` rows created from
  the console (`title`, `body`, `starts_at`, `ends_at`, all required; no admin page). The
  `application` layout shows the `live` ones as dismissible `.alert-primary`s under the navbar
  (`layouts/application/_announcements`). The body is plain text with line breaks and may hold
  `<a href>` links to the page it's about; everything else is stripped. Dismissing one adds its
  id to the `dismissed_announcements` cookie (`announcement_controller.js`), read by
  `live_announcements`.
- A redirect that crosses layouts (e.g. sign-out) triggers Turbo's full reload, which loses the
  flash; submit those forms without Turbo (`form: { data: { turbo: false } }`).
- Mark invalid fields with the `field_class(record, attr)` / `field_error(record, attr)` helpers (Bootstrap `is-invalid` + `invalid-feedback`); Rails' `field_with_errors` wrapper is disabled in `config/initializers/field_error_proc.rb`.
- Three layouts: `application` (signed-in app, navbar), `auth` (sign-in/up and password pages,
  split with the brand panel on the left) and `marketing` (the public home page). Each keeps its
  **own full `<head>` on purpose** — don't extract a shared head partial; they must be changeable
  independently. A partial only one layout uses lives in `layouts/<layout>/`; `shared/` is for
  partials used from more than one place, and a feature's own partials stay in its folder
  (`agents/launcher`, not `shared/`).
- `/` is `habits#show` for everyone: signed-in users get the Habits page, guests get
  `marketing/show` in the `marketing` layout (users open the bookmarked root, so no redirect and no
  separate `/habits` URL). When a real dashboard arrives, `/` becomes `dashboard#show` (taking
  the guest branch) and Habits moves to `/habits`. Every other signed-in page still sends guests
  to sign-in.
- The marketing page's product previews are static HAML built from the app's own classes
  (`.week-table`, `.db-icon`, `.db-stat-*`, `.recovery-sheet`, and the real `finance/summary`
  partial fed a literal month), marked `inert`; its own styles are `.marketing-*`. Top to
  bottom: the hero, "Things you can ask" (`marketing/examples`: log, log, then change an
  entry), "Where it all lands" (`marketing/lands`: `.marketing-pills` of every built-in tracker,
  habits then finance, from `@trackers`, so new catalogue trackers show up by themselves; then
  the week preview beside the summary and a static `marketing/budget`), "No email? No problem."
  (`marketing/no_email`, `#no-email`), set up merged with AI privacy (`marketing/setup`: three
  numbered `.marketing-steps` chips, three short promise cards, then an Optional card each for
  Accru AI and "Your AI app") and the CTA. Keep the copy minimal: sections lead with a visual,
  and short chips or titles beat explanatory paragraphs.
- The hero (`marketing/hero`) opens with the tagline and descriptor, then the sign-up choice
  (`marketing/signup`, which the CTA repeats): the highlighted `.marketing-noemail`
  pill (its "No email" tag jumps to `#no-email`, its text goes to `/register/no_email`; a sheen
  sweeps it), "or" a plain "Sign up with email" (`/register/email`). On phones
  that `.marketing-signup` row is fixed to the bottom of the screen in an `.app-tabbar`-style
  pill (same markup, CSS only), so the hero opens on the tagline. Below is
  a collage: Accru AI, "Your AI app" (neutral `--db-ext-*` colours, always dark through its own
  `data-bs-theme="dark"`, so it reads as a separate app) and the entry form, each with an
  arrow into the mini Habits or Finance page under a
  "Daybook" caption (no box around them; Finance has the `bi-stars` "Ask Accru AI" pill). The
  two pages overlap: Habits plays in front until 11s, then they shuffle (`marketing-sink` /
  `marketing-rise`) and Finance comes forward. Habits' Entries card has a fixed height so new
  entries push older ones down instead of moving Finance. Each window is the app's real
  classes shrunk with CSS `zoom`. The collage starts at `lg` (992px); below 1200px its
  Daybook pages show only Entries (page heads, week grid, summary and Budget hidden). Below
  `lg` the same markup fits one screen: `.marketing-turns` pills name the sources, which take
  turns in one `.marketing-sources` slot (22s keyframes), a `.marketing-drop` arrow leads into
  an Entries-only Daybook slot, Habits slides to Finance at 11s, and Accru AI's unsent messages
  (`.marketing-grow`) take no space. Desktop and phone share the `marketing-at-N` timings.
- The hero and "Things you can ask" play as CSS sequences: elements start at their
  `.marketing-at-N` (N tenths of a second; the asks set it per card from `:nth-child`) while
  their container is `.is-playing`, which the HTML starts with, so they play once without JS
  and end on the finished state the markup holds. Start times and durations are multiplied by
  `--marketing-pace` (1.3 on `.marketing-stage`, so the hero's 22s script plays in 28.6s; 1 on
  `.marketing-asks`); the timings in these notes are before pace. `loop_controller.js`
  (`length` in ms: 28600 for the hero, i.e. 22000 × pace, 9100 for the asks) restarts the
  sequence when it first scrolls into view, adds
  `.is-ending` (clears the new bits) before each restart and loops; reduced motion shows the
  finished state.
- The marketing page shows every way to log (tap it in the app, ask Accru AI, or connect an AI
  app) and keeps AI optional: name "Claude, ChatGPT or another AI app", never only those two,
  and keep the "Daybook sends nothing to an AI unless you choose to" promise true by making
  any new AI feature opt-in. Copy says "type" or "ask", never "say": there's no voice input.
- The privacy policy is `/privacy` (`PrivacyController`, `marketing` layout, sections in
  `app/views/privacy/`), written for India's DPDP Act 2023 with Accruett (an individual in India)
  as Data Fiduciary, data in AWS Mumbai, requests to support@accruett.com, deletion within 30 days
  and users 18+. It's linked from the marketing and auth footers, the sign-up consent line, the
  account dropdown, the OAuth consent page and `op_policy_uri` in the auth-server metadata.
  **Update it (and its "Last updated" date) whenever what we collect, store, share or send to
  third parties changes**; it promises to email users before changes that affect their data
  (a no-email account gets an announcement instead).
- The terms of use are `/terms` (`TermsController`, `marketing` layout, sections in
  `app/views/terms/`), linked everywhere the privacy policy is (`op_tos_uri` in the metadata).
  They limit liability "to the fullest extent the law allows" (capped at what the user paid in
  the last 12 months), say Finance isn't financial advice, and choose Indian law. They promise
  30 days' notice before shutting Daybook down and notice before significant changes, by email
  or, for no-email accounts, an announcement; if paid plans arrive, update them (and add refund
  terms) before charging anyone.
- Pricing is `/pricing` (`PricingController`, `marketing` layout): a Free card (₹0, credits
  from `User.new.monthly_agent_credits` / `daily_agent_credits`, a new account being on Free) and
  a "Coming soon" Plus card (₹50/month: more Accru AI credits, your own habits, and supporting Daybook, explained in an
  info popover). Nothing is charged yet; when Plus goes live, update this page with the terms.
  Custom trackers are pitched as habits only, since Finance stays at three trackers.
- The marketing header links Pricing (and the footer does too); on phones it keeps Sign in (or
  Open Daybook) visible and puts the rest in a `bi-list` dropdown (`.dropdown.d-sm-none`).
- Search and link-preview meta (description, Open Graph, Twitter, canonical) live only in the
  `marketing` layout; canonical and `og:url` are the current page's URL. The `auth` layout renders one panel, `layouts/auth/_panel` (tagline,
  features, a sample week and a Left over tile), on every auth page.
- Each layout has a `daybook-layout` meta with `data-turbo-track="reload"` and a different value, so Turbo does a full load when crossing layouts (the `<html>` theme attribute would otherwise carry over). Keep it when adding layouts.

## Styling & theme

- Daybook is an Accruett product, shown as "Daybook by Accruett": "Daybook" leads and "by
  Accruett" is smaller muted text (`.brand-by`), never the accent colour. It appears under the
  brand in every layout, in the auth and marketing footers, emails, the
  marketing layout's description/Open Graph tags, the static error pages in `public/` (self-contained HTML with
  inline CSS copying the Ocean tokens, since the app may be down) and the MCP server's `title` and
  `resource_name`; MCP tool responses carry no branding.
- Tagline is "Every day, accounted for." and the descriptor is "A daily log for habits and
  finance." (say "finance", not "money", in copy). Where both fit (meta/OG description, PWA
  manifest) the tagline leads; emails sign off with the tagline, and the MCP server description
  uses only the descriptor.
- Look is "Ocean" in the Sage style: soft blue-grey ground, deep ocean-blue accent (light
  `#24597e`, dark `#8cc4e8`), Plus Jakarta Sans (vendored in `vendor/assets/stylesheets/fonts`,
  loaded via `@font-face` in `application.css`). Shapes: `.db-card`s are borderless with
  `--db-radius-card` (22px) and `--db-shadow`; buttons, pagers, nav links and tabs are pills
  (`.btn-soft` is the accent-tinted secondary button); tracker icons and week cells are circles.
  The finance summary is light cards: Income, Spent, Invested and Left over as `.col-6` cards
  (two to a row at every width), then a `.progress-stacked` split bar and legend in a full-width
  card; the dark `--db-panel` (`.db-card-panel`) is only for the auth panel, the recovery sheet
  and marketing tiles.
- Phones (below `sm`) use a 93.75% root size, so rem-based text, spacing and icons all tighten
  together for a more native feel; size new things in `rem` so they follow. Real inputs and
  selects stay at 16px there, because iOS Safari zooms into any field smaller than that.
- Form fields are one compact size everywhere, auth pages included: `.form-control` /
  `.form-select` at Bootstrap's small size (0.875rem, ~31px tall; ~33px on phones, whose
  16px text stays) under a 0.8125rem `.form-label`;
  don't add per-page field sizes. On phones, modals are 95% wide and centred.
- The public layouts follow the same scale: `.auth-title` is 1.6rem on phones like `.page-title`,
  auth subtitles are `p.auth-lead`, the auth submit button is 44px tall, and the auth
  form is centred vertically at every size (the shell is `100dvh` tall so phone toolbars don't
  push it off-centre). Every auth-layout page (sign-in, sign-up, password, recovery,
  confirmation and OAuth consent) puts its content in a `.card.db-card.auth-form-card` at every
  size, with the centred title and lead above it and the `.auth-switch` link below it; only
  Sign in has an icon above its title. The marketing page uses regular `btn`s,
  not `btn-lg`, and its header shows only Sign in on phones (the hero has both sign-up links).
- All colours are `--db-*` tokens in `app/assets/stylesheets/application.css`, mapped onto Bootstrap's `--bs-*` vars (including `--bs-primary`/`--bs-danger` and their
  `-rgb`, so `text-bg-*` and `text-danger` use Ocean colours). Prefer Bootstrap utilities and these tokens over new hard-coded colours.
- A tracker's colour is its `tint-*` class (Income green, Expense red, Investment teal); anything
  standing for a tracker (icons, `+` buttons, summary bars) uses that tint, never a per-key colour.
- App icons in `public/`: `icon.svg`/`icon.png` (rounded), `icon-maskable.png` (full-bleed, mark
  in the safe zone) and `apple-touch-icon.png` (180px, square). Both layouts link the PWA manifest
  (`app/views/pwa/manifest.json.haml`) and set `theme-color` to the paper colour.
- Light/dark: the navbar's theme menu (`layouts/application/_theme_menu`, `theme_controller.js`)
  offers Light, Dark and System and saves the choice in a `theme` cookie (no cookie = System),
  read by `theme_choice`. The `application` layout renders `data-theme-choice` (plus
  `data-bs-theme` for an explicit choice) and two `theme-color` metas whose `media` follows the
  choice (`theme_color_media`) so there's no flash. Its inline head script is the one place that
  turns the choice into `data-bs-theme` and meta `media` (System follows the OS; Bootstrap 5.3
  dark mode); `theme_controller.js` only saves the choice and dispatches `theme:change`. The
  `auth` and `marketing` layouts honour the same cookie with their own copy of the head markup
  and script (no `theme:change` listener), but have no theme menu; their styles use only
  `--db-*` tokens so they work in both themes.
- Every Bootstrap var overridden in the light token block must also be overridden in the `[data-bs-theme="dark"]` block — the light block also matches `:root`, so a missing dark override silently leaks light values into dark mode.

## CSS components

- Styles live in `app/assets/stylesheets`: `application.css` (tokens, base, `tint-*`),
  `components/` (one file per component) and `layouts/` (`app`, `auth`, `marketing`). Propshaft
  loads them sorted by path, so layouts come last; keep a component and its modifiers in one
  file, with its phone `@media` block beside it.
- Classes are generic and never named after a page: no `.finance-*`, `.habits-*` or `.chat-*`.
  Our classes start with `db-` (Daybook) and sit on the Bootstrap class they extend; button
  variants follow Bootstrap's `btn-*` (`.btn-soft`, `.btn-icon`). Use Bootstrap utilities for
  spacing and flex before adding a class. Only the public layouts keep their own `.auth-*` and
  `.marketing-*` styles.
- Anything card-like is a `.card` with a `db-card` modifier, never a hand-made box:
  `.db-card` (surface + shadow; `.is-selected` adds an accent ring), `.db-card-soft`,
  `.db-card-outline` (bordered, no background), `.db-card-tile` (smaller radius and padding, for
  list tiles), `.db-card-tint` + `tint-*` (tinted background), `.db-card-panel` (the dark
  panel; it remaps the body, emphasis, secondary, link and border colours, so
  `.text-body`, `.text-body-secondary`, links and borders work inside) and `.db-card-link` (a bordered link card).
  A one-off tweak to a card goes in an inline `style` setting its `--bs-card-*` vars (with
  `-# haml-lint:disable InlineStyles`), not a new class.
- The rest: `.db-icon` (round tinted icon, `-lg`; `tracker_icon` renders it),
  `.badge.db-badge` (muted pill; `-accent`, `-danger`), `.btn.btn-icon` (round ghost icon
  button; `-filled`), `.nav.db-segmented` (pill switch, `-fill` for equal widths; the active
  link takes its `tint-*`), `.db-chip-tabs`, `.nav-underline.db-nav-underline`,
  `.progress.db-progress` (also on `.progress-stacked`; bars take `tint-*`), `.db-legend` +
  `.db-dot`, `.db-stat-label`/`.db-stat-value`, `.db-meta`, `.db-details` (a `dl` grid),
  `.db-group`/`.db-group-title`, `.db-tile-*`, `.db-field-row`, `.db-switch`,
  `.db-steps`, `.db-prose` (privacy and terms), `.empty-state` (+ `.db-empty-features`), `.page-head` (+
  `.page-head-toolbar`, `.page-title`, `.page-subtitle`), `.pager` and `.text-tint`.
  `.modal-content` is styled globally, so every modal matches the entry modal.

## Email

- Production sends through AWS SES SMTP (`ap-south-1`, Mumbai) — plain Action Mailer `:smtp`, no
  AWS gem. SMTP credentials live in Rails credentials under `ses.smtp_username` /
  `ses.smtp_password`: SES "IAM SMTP credentials" (username starts `AKIA`), not IAM access
  keys and not "Mail Manager SMTP" credentials (`inp…`), which the standard endpoint rejects.
- Mail is from `Daybook by Accruett <no-reply@accruett.com>` (`ApplicationMailer`), and both
  mailer layouts end with a "Daybook by Accruett" sign-off; `accruett.com` is
  verified in SES as a domain identity with DKIM, so any `@accruett.com` sender works. Development uses `letter_opener`, tests `:test`.
- HTML emails share `layouts/mailer`: a white card on paper with a logo header (`/icon.png`)
  and the sign-off, styled with copied Ocean hex values (email can't read CSS variables). Each
  email greets the user by name and puts its main action in `shared/email_button` (a button plus
  the link written out); text parts stay plain.
- Always send with `deliver_later`. Bounce/complaint handling (SNS) isn't set up yet.

## Deployment

- Kamal to one EC2 box (Ubuntu, `ssh` user `ubuntu`) at `https://daybook.accruett.com`. The image
  is built locally from the git `HEAD` (commit before deploying) and pushed over SSH via Kamal's
  local registry (`localhost:5555`); no external registry. `kamal-proxy` handles SSL.
- Postgres is the `daybook-db` accessory (`postgres:17`) on the same box; the app's database is
  `daybook_app_production`. `daybook_production` in that container belongs to the retired
  portfolio app — leave it alone.
- Active Job uses Solid Queue and the cache uses Solid Cache, in development and production,
  each in its own database next to the primary (`daybook_app_production_queue` / `_cache`,
  `daybook_development_queue` / `_cache`); `db:prepare` creates them and loads
  `db/queue_schema.rb` / `db/cache_schema.rb`. They're set once in `config/application.rb`;
  `test.rb` overrides them (`:test` / `:null_store`, `solid_queue.connects_to = nil`) because
  test has no queue database.
- The queue database has its own `max_connections: 5` (worker threads 3 + 2 that Solid Queue
  needs); raise it if you raise the worker `threads` in `config/queue.yml`.
- Solid Queue runs inside Puma when `SOLID_QUEUE_IN_PUMA` is set (`deploy.yml`, `Procfile.dev`),
  so use `bin/dev` locally, not bare `bin/rails server`, or jobs sit in the queue. Recurring
  tasks live in `config/recurring.yml`; `spec/config/recurring_spec.rb` checks each schedule
  parses and each command's method exists.
- Backups: `Backups::Dump` (nightly, `config/recurring.yml`; `bin/rails backups:dump`) runs the
  app image's `pg_dump` (Debian's client must match the `postgres:17` server's major version)
  on `daybook_app_production` and uploads it to S3 in `ap-south-1` with `aws-sdk-s3`'s
  `TransferManager` (multipart past 100 MB), sending `If-None-Match: *` because the IAM user
  may only create new keys (no get, list, delete or overwrite; policy in `docs/backups.md`).
  Credentials are `backups.bucket`, `access_key_id`, `secret_access_key`, read with
  `backups!` so a missing section fails before dumping. A 28-day bucket lifecycle rule, not
  code, prunes them, keeping the privacy policy's "no more than 30 days". A failed run is
  reported like any error. Every account deletion (`Accounts::Destroy`) emails support
  (`UsersMailer#account_deleted_for_support`, the user id and time only) so a restore can
  delete those accounts again. Restore steps are in `docs/backups.md`.
- Container logs are capped by the root `logging` in `deploy.yml` (10m × 3 files, app and
  accessories alike; Docker rotates by size only), meant to cover a few weeks. Logs must not
  hold secrets or personal content: `filter_parameters` hides passwords, tokens, OAuth codes,
  emails, names, entry `data`/`note` and Accru AI `text` (checked in
  `spec/config/filter_parameter_logging_spec.rb`), and `active_job.log_arguments` is off so
  job arguments (e.g. a deleted user's email) aren't logged. Add new sensitive params there.
- Production reads `config/credentials/production.yml.enc` (edit with `bin/rails
  credentials:edit --environment production`), committed and baked into the image; only
  `config/credentials/production.key` is secret, sent as `RAILS_MASTER_KEY` by `.kamal/secrets`. Export `DAYBOOK_DATABASE_PASSWORD`
  (the password Postgres was first initialised with) before running Kamal;
  `.kamal/hooks/pre-connect` stops Kamal if it's empty.
- `bin/docker-entrypoint` runs `db:prepare` then `db:seed` on boot, so tracker catalogue changes go
  live with the deploy. Don't run SSH or `kamal` commands against the server yourself — hand them
  to the user.

## MCP server (AI connectors)

- Users add `https://daybook.accruett.com/mcp` as a connector in Claude / ChatGPT. It runs in the
  Rails process: `McpController < ActionController::API` builds an `MCP::Server` (official `mcp`
  gem) per request through a stateless `StreamableHTTPTransport` with JSON responses, passing
  `server_context: { user: }`. `dns_rebinding_protection` is off because Rails `config.hosts`
  checks the host and every call needs a bearer token.
- Tools live in `app/tools/mcp/<name>_tool.rb` (`Mcp::` module, not the gem's `MCP`;
  `MCP::Tool` subclasses, `tool_name` in snake_case),
  are listed in `McpController#server`, and stay thin: scope through `server_context[:user]` and
  call the same services as the web (`log_entry` → `Entries::Create`). Return failures as
  `MCP::Tool::Response.new(…, error: true)` with text the AI can act on; the gem already checks
  arguments against `input_schema`. Each tool's specs go through `tools/call` in
  `spec/tools/mcp/<name>_tool_spec.rb` (request specs sharing the `"MCP client"` context in
  `spec/support/mcp_client.rb`); authentication, rate limits and the protocol stay in
  `spec/requests/mcp_spec.rb`.
- `/mcp` is rate limited to 60 requests a minute per user (all their tokens together; by IP
  before authentication). Over the limit it answers 429 with `Retry-After` and a JSON-RPC error
  the AI can read.
- MCP and agent tools name trackers by `key` (`tracker_key`), never by database id, looked up
  through the user's active subscriptions.
- MCP tools: `list_trackers`, `list_entries`, `log_entry`, `modify_entry` and `delete_entry`.
  `list_entries` reads `user.entries` (switched-off trackers included, like the web's edit) for
  at most 14 days at a time, newest first, optionally one `tracker_key`; its entry `id`s are how
  `modify_entry` and `delete_entry` name an entry. `modify_entry` goes through
  `Entries::Update`, so values and the note left out stay as they are and `""` clears them; the
  tool tells the AI to send only what the user asked to change. `delete_entry` calls
  `entry.destroy` (like the web) and returns the deleted entry, so the AI can say what went or
  log it again. The consent scope text, the Connected apps subtitle, the
  privacy policy's "AI connectors" section and the terms all say what a connected app can do; keep them in step when a tool adds a new ability.
- OAuth 2.1 is Doorkeeper 5.x (`config/initializers/doorkeeper.rb`): authorization code only,
  PKCE S256 forced, refresh tokens rotated, tokens hashed, 1-hour access tokens from the
  `Authorization` header only, single scope `mcp`. Its `base_controller` is
  `ApplicationController`, so `/oauth/authorize` reuses our cookie sign-in and redirect-back.
  Plain http redirect URIs are allowed only for loopback (`localhost`, `127.0.0.1`, `::1`).
- Tokens are `OauthAccessToken < Doorkeeper::AccessToken` (`access_token_class`). A connection
  lasts 90 days from consent, not from the last refresh: `connected_at` is copied from the
  previous token on each refresh. A new consent revokes that user's earlier tokens for the
  same client (Doorkeeper's `revoke_previous_authorization_code_token`), so only one connection
  per client stays live. Past 90 days, `Oauth::TokensController` refuses the refresh with
  `invalid_grant` and a "sign in again" `error_description`, so the client re-runs the OAuth
  flow. `/mcp` itself only checks the 1-hour access token.
- Two daily tasks run from Solid Queue's schedule in `config/recurring.yml` (production only):
  `Oauth::NotifyExpiringConnections` emails users (`OauthMailer#connection_expiring`) about
  connections expiring 24–48h from now, and `Oauth::Cleanup` deletes revoked and expired tokens,
  unused expired codes, and clients over a day old that were never authorized. Used (revoked)
  codes are kept as the record that a client was authorized, so its `client_id` keeps working
  after its tokens are cleaned up. `bin/rails oauth:notify_expiring` / `oauth:cleanup` run them
  by hand.
- We add what Doorkeeper 5 lacks: `WellKnownController` (RFC 8414 auth-server and RFC 9728
  protected-resource metadata, literal hashes that must match the initializer) and
  `Oauth::RegistrationsController` (RFC 7591 dynamic registration, public clients only, named
  after the redirect host when `client_name` is missing). `/mcp` answers 401 with
  `WWW-Authenticate: Bearer resource_metadata=…` so clients can discover the rest.
- The consent page is `app/views/doorkeeper/authorizations/new` in the `auth` layout; its forms
  are `turbo: false` because the response redirects to the client's site. It leads with the
  redirect host, not the self-chosen client name, which is capped at 100 chars.
- "Connected apps" (`Settings::ConnectedAppsController`, `/settings/connected_apps`)
  lists `Doorkeeper::Application.authorized_for(user)`, each with "Expires in N days"
  (`connection_expiry(user.connected_at(application))`); Disconnect revokes that user's tokens and
  grants for the app but keeps the client row. Other OAuth web pages and endpoints go under
  `Oauth::`. The old `/oauth/authorized_applications` URL (in expiry emails already sent)
  redirects to it.

## Settings

- Settings is a set of tabs, each its own page and URL under `namespace :settings`, with its
  controllers in `app/controllers/settings/` and views in `app/views/settings/`: Account
  (`/settings/account`, `Settings::AccountsController`), Connected apps
  (`/settings/connected_apps`, `Settings::ConnectedAppsController`) and AI (`/settings/ai`,
  `Settings::AiController`). Each page starts with `render "settings/header", tab:,
  subtitle:`, which draws the "Settings" page head and the `.db-nav-underline` nav (a
  `nav-underline` of links, the one matching `tab:` `active` with `aria-current`). The tab is
  passed explicitly because `current_page?` is false on the failed PATCH that re-renders a page.
  Add a new tab by adding its link there; don't use Bootstrap JS tabs, so failed submits and
  deep links land on the right tab.
- `/settings/account` (`Settings::AccountsController`, singular `resource :account`) is the
  signed-in user's own page; account features (delete, export, devices) go on it, their
  controllers under `Settings::Account::` (`app/controllers/settings/account/`) and services
  under `Accounts::`.
  Its forms work on a fresh `User.find(Current.user.id)` so a failed submit doesn't change the
  navbar name. Its `show` view declares strict locals (`user:`, `delete_attempts_left:`), so
  every controller that renders it, including the `Settings::Account::` ones on a failed
  submit, passes them.
- Name: `Accounts::Update`. Password: `Settings::Account::PasswordsController` →
  `Accounts::ChangePassword`, which needs the current password (`password_challenge`, saved on
  context `:password_change`) and signs out every other session, keeping the current one, and
  revokes all the user's OAuth tokens and grants (connected apps), all in one transaction so a
  new password never leaves old sessions or tokens live. It's rate limited like sign-in (10 per
  3 minutes).
- Devices: the account page lists the user's sessions (`accounts/_device`, named by
  `device_name` from the `useragent` gem), this device first with a "This device" badge and no
  Sign out of its own (the navbar's Sign out covers it).
  `Settings::Account::SessionsController#destroy` and
  `Settings::Account::OtherSessionsController#destroy` scope through
  `Current.user.sessions.where.not(id: Current.session.id)`, so the current session and other
  users' sessions answer 404.
- Download your data: `Settings::Account::ExportsController#show`
  (`/settings/account/export.json`, 5 an hour per user) sends `Accounts::Export.call(user)` as
  a JSON attachment: a plain Hash of `account`, `trackers` (every subscription, switched-off
  included; `fields` for user-made ones), `entries`, `budgets`, `devices`, `connected_apps`,
  `tell_daybook_requests` and `recovery_codes`. When we start storing something new about a
  user, add it to the export (the privacy policy points users to it).
- A session's name for display is `Session#device_name`.
- Email can't be changed at all yet, by the user or through support; the page shows it as
  plain text (no input) and doesn't offer a way to change it.
- Delete account: `Settings::AccountsController#destroy` → `Accounts::Destroy`, confirmed by the
  current password (`current_password`, its own error key so the Password card isn't marked).
  It deletes the user at once (no grace period) through the `dependent:` associations, keeps their
  `agent_requests` anonymised (`user_id` nulled, text cleared, usage and cost kept), emails
  `UsersMailer#account_deleted` with the name and address as plain strings (the job can't load a
  deleted user), and redirects to the marketing page (`turbo: false`, so `turbo_confirm` can't
  work; `confirm_controller.js` asks with `window.confirm` on submit instead). The form lives in
  the `#delete-account-modal` Bootstrap modal, opened from the card's button; after a failed
  submit `modal_controller.js` reopens it (`data-modal-open-value`), and closing it resets the
  form and clears the field error. Attempts are capped at 3 per
  user per hour by a `cache_store` counter in the controller (not `rate_limit`, so the page can
  show attempts left).

## No-email accounts

- An account has either an email or a `username`, never both (a check constraint). The UI says
  "No-email account", never "anonymous" (we still keep IPs, devices and entries); code says
  `no_email` (`User.no_email`, `User.with_email`, the factory's `:no_email` trait). A no-email
  user can never add an email.
- The username is `adjective-animal-NNNN` from `Users::GenerateUsername` (word lists in
  `config/usernames.yml`), and `name` is set to it; neither can change (`Accounts::Update`
  refuses a name change). `normalizes :username` turns spaces, `_` and `.` into `-`, so
  sign-in forgives them.
- Sign-in takes one `login` (email or username). Besides the per-IP limit, a `per_login`
  `rate_limit` keys on the normalised login. The email-confirmation check applies only to
  email accounts.
- Sign-up: `/register` is a choice page (`RegistrationsController#choice`) of two link cards,
  "With my email" (`/register/email`, `RegistrationsController#new`) and "No email"
  (`/register/no_email`, `NoEmailRegistrationsController`, 5 a day per IP). Step 1 shows the
  generated username, kept in the `session` so it can't be swapped, with a required warning
  tick; `Users::RegisterWithoutEmail` creates the user and signs them in. Step 2
  (`/register/no_email/codes`) shows the username and 10 recovery codes as a sheet to
  download, print or copy, and ends once one code is typed back (`recovery_codes_saved_at`);
  until then `require_saved_recovery_codes` sends every signed-in page there.
- Both sign-up forms include `SignUpProtection` (after their `rate_limit`s): a Cloudflare
  Turnstile check (`shared/turnstile`, rendered explicitly by `turnstile_controller.js` so it
  survives Turbo; `Turnstile::Verify` fails open when Cloudflare can't be reached or answers badly, but a
  blank token is refused; if a blocker stops the script, the widget says so and the next visit
  retries) and at most
  `SIGN_UPS_PER_IP` (3) successful sign-ups per IP a day, email and no-email together, counted
  in `cache_store`. The first refused attempt emails support
  (`UsersMailer#sign_up_limit_reached_for_support`, the IP and day). Keys are
  `turnstile.site_key` / `secret_key` in production credentials (`config.x.turnstile`);
  other environments use Cloudflare's always-pass test keys. Email sign-ups refuse
  `config/disposable_email_domains.yml` domains and their subdomains (on create only).
- Recovery codes (`RecoveryCode`) are 10 `xxxx-xxxx` codes stored as SHA-256 digests;
  `Accounts::GenerateRecoveryCodes` is the only place plaintext exists (and the session during
  signup step 2). Settings → Account has a Recovery codes card for these users. `/recover`
  (`Accounts::Recover`) resets the password with a code, signs out everywhere and revokes
  OAuth tokens; it's reached from "Forgot password?".
- No email means no email paths: `account_deleted` and the connection-expiry email are skipped
  for them, and announcements take the place of email notices (privacy policy and terms say
  so).
- `Accounts::DeleteAbandoned` (daily, `config/recurring.yml`; `bin/rails
  accounts:delete_abandoned`) deletes no-email users inactive (`last_active_at`) for 6 months,
  and those who didn't finish step 2 within a day.

## AI agent (Accru AI)

- A built-in agent that logs entries from a typed sentence, for users who won't connect their
  own AI app. Code says "agent"; the UI says "Accru AI", never "Accru" alone (Settings tab
  "Accru AI"; its button says "Ask Accru AI"). Where people first meet it (the Settings card,
  the marketing page, privacy and terms) it's introduced as "Daybook's (built-in) AI agent",
  "powered by the AI you choose", so it never reads as Accruett's own model; the agent's
  instructions open with the same name.
- Opt-in: `users.ai_provider` (`anthropic` / `openai` / `gemini`, null = off) is chosen in
  Settings → Accru AI. Daybook pays with its own keys (credentials `anthropic.api_key`,
  `openai.api_key`, `gemini.api_key`, read in `config/initializers/ruby_llm.rb`). Each provider's
  name, model and Bootstrap icon live in `AgentRequest::PROVIDERS`; the icon shows only in
  Settings → Accru AI, because Accru AI is Daybook's agent, so its button uses `bi-stars`, never a
  provider's logo. `Agents::Ask` passes `assume_model_exists: true`, since ruby_llm's registry
  lags new models, so check a model ID against the provider's docs instead. ruby_llm has no
  global output cap, so `DaybookAgent` sets `max_output_tokens 512` for every provider (a turn
  is a tool call or a short reply; reasoning tokens count against it on models that think).
- Built on the `ruby_llm` gem: `DaybookAgent < RubyLLM::Agent` (`app/agents/`) declares the
  `user` input, its instructions (`app/prompts/daybook_agent/instructions.txt.erb`, fed today's
  date and the user's switched-on trackers) and its tools. There is **one agent**: a new ability
  (edit, delete…) is a new tool in its `tools` list plus a line in its instructions, not a new
  agent, so the model picks the right tool itself. `Agents::Ask` refuses blank text, records an
  `AgentRequest`, replays the conversation's earlier turns and runs
  `DaybookAgent.chat(user:, provider:, model:).ask(text)`, saving `asked` (whether this turn
  called `ask_user`) on the request and returning
  `{ entries:, changed:, deleted:, reply:, failed:, conversation_id: }`. `entries` (logged), `changed` and
  `deleted` come from the tools themselves (`chat.tools[:log_entry].entries`, and likewise
  `:modify_entry` and `:delete_entry`), never a timestamp query, so entries saved elsewhere meanwhile aren't credited, and they're
  returned even when the AI fails partway.
- Agent tools are `RubyLLM::Tool`s in `app/tools/agents/`, kept separate from the MCP tools in
  `app/tools/mcp/` (no shared wrapper); both call the same services (`Agents::LogEntryTool` →
  `Entries::Create`). Return recoverable failures as `{ error: "…" }` so the model can retry.
- Each `AgentRequest` records the `credits` it cost: the provider's `credits` in
  `AgentRequest::PROVIDERS` (1 credit ≈ $0.0015 of real cost, a whole number, so cheaper models
  round up to 1). Follow-ups in a conversation cost 0, and a failed request is refunded to 0.
  Blank text creates no request.
- Credits are limited per month (`user.monthly_agent_credits`) and per day
  (`user.daily_agent_credits`), both in Mumbai time. These two methods are the one place
  that decides a user's limits (a paid plan changes them there); today they return the Free
  plan's `User::FREE_MONTHLY_AGENT_CREDITS` (200) and `FREE_DAILY_AGENT_CREDITS` (10); Pricing
  reads them from `User.new`, since guests have no user. They're the same for every free
  account, email or no-email, from the day it signs up (no-email is a selling point, so no
  wait). The month cap bounds the worst-case cost (~$0.30 a user); the day cap is what most
  people meet. The month runs from the signup anniversary (`user.credits_month`, a Date range counted from `created_at`;
  the 31st falls back to a shorter month's last day without drifting), like a billing
  anniversary; a paid plan will anchor it to the subscription date instead. The day resets at
  midnight. `Agents::Credits.call(user)` is the read model and returns
  `{ month_left:, today_left:, month_resets_on: }`, summed from `agent_requests.credits`. `Agents::Ask` checks and creates the request under
  `user.with_lock`, so two tabs can't both spend the last credit. When there aren't enough
  credits it refuses without calling the AI, and says which limit ran out and when the credits
  come back. Follow-ups cost 0, so a question Accru AI asked can always be answered. Paid
  plans will raise these numbers.
- Credits show in two places. The panel's `agents/_status` shows "Claude · 7 credits left
  today" (`agent_credits_left_today`, the smaller of the two limits), in `text-danger` once
  it's below one message's cost. It's re-rendered after each turn. Settings → Accru AI shows each
  provider's credits a message next to its name, plus a Credits card with this month's and
  today's credits left and when they come back.
- One job: it logs, changes and deletes entries, changing or deleting only an entry the
  message names (by tracker, and day or value when there are several); otherwise it asks
  which one through `ask_user`. Its tools are `log_entry`, `list_entries`,
  `modify_entry` and `delete_entry` (same rules as the MCP ones) and `ask_user`; the
  instructions allow `list_entries` only when the message refers to earlier entries ("same as
  yesterday") or asks to change or delete one.
- It asks back only for missing required values, through `ask_user`, which records the
  question on the tool. A conversation continues only when this turn called `ask_user`: then
  `conversation_id` is the conversation's first request, every follow-up stores it
  (`agent_request.conversation`, `follow_ups`) and the next message replays the earlier turns
  as plain user/assistant text (`message`/`reply`, skipping failed turns; no tool calls) after
  freshly rendered instructions. Otherwise it's nil and the conversation ends; a failure
  returns the incoming id so a retry continues. The composer carries it in a hidden field,
  and closing the panel blanks it. What's sent (the message, tracker names and fields, the
  conversation's earlier turns, and up to 14 days of entries when it lists them; never the
  user's name or email) is in the privacy policy's "Accru
  AI" section and the Settings → Accru AI "What's sent" card; update both if that changes.
- Each `AgentRequest` is also the conversation log, for the admin only (read it in the console;
  there's no admin page): `model`, `message`, `reply`, `transcript` (every one of
  `chat.messages` as its full `to_h`, unfiltered: each message once, including per-call tokens,
  `finish_reason` and thinking; a call's input is the messages before it), `input_tokens`,
  `output_tokens`, `cost`
  (USD, priced from the provider's `pricing` in `AgentRequest::PROVIDERS`, not
  ruby_llm's registry; change it whenever the model or its price changes, including the
  cache-read price for OpenAI and Gemini's automatic caching, or `cost` is
  nil; `DaybookAgent` doesn't turn on prompt caching, so there are no cache-write prices: add
  them if it ever does) and `error` (a `RubyLLM::Error` or `Faraday::Error`, since ruby_llm lets timeouts and
  connection failures through as Faraday's; recorded and returned as `failed: true`, not
  raised). `Agents::Cleanup` (daily,
  `config/recurring.yml`; `bin/rails agents:cleanup`) clears the text fields after 30 days,
  as the privacy policy promises, and keeps the row for usage and cost.
- Chats (`/chats`, `AgentsController#index`, the third nav tab) lists the last 30 days of
  conversations by day from `Agents::History.call(user)`: `{ days: [{ date:, chats: [{ id:,
  message:, reply:, at:, messages:, state:, entries: }] }] }`, where `state` is `:waiting`,
  `:failed`, `:unanswered` or `:done` and `entries` are those the chat logged (still existing;
  changes and deletes aren't recorded, so they show only in the reply). On phones a tile is just
  the icon and the one-line truncated message, plus the reply line while it's `:waiting`; the
  rest of a row shows from `sm` up. While `agent_on?` is
  false it renders `agents/off` (a link to Settings → Accru AI). A row
  is a `data-turbo-stream` GET to `agents#show` (`/chats/:id`), which fills `#agent-messages`
  with the chat (`agents/_chat`) and replaces the composer; its divider is the panel's `loaded`
  target, whose connect opens the panel. There's no separate chat page or panel.
- Only one conversation can be resumed: `user.open_agent_conversation`, the conversation of
  the latest error-free request if that request `asked` today (Mumbai). It's "Waiting for your
  answer" in Chats and opens with its `conversation_id` in the composer; any other chat opens
  read-only, so sending starts a new one. Today-only keeps the replayed turns' dates right and
  caps free follow-ups. A conversation stops being open after `AgentRequest::MAX_FOLLOW_UPS` (3)
  follow-ups (`follow_ups_left`; failed ones don't count), and on the last one `ask_user`
  refuses (`last_turn:`), so Accru AI never asks a question that can't be answered. `Agents::Ask` continues a conversation only when the `conversation_id` it's sent
  is the open one; any other id starts a new, paid conversation, so free turns can't be forged.
- UI: `agents/launcher` renders the floating `.agent-fab` (in a fixed `.agent-fab-dock`
  holding a `.container`, so it lines up with the content's right edge; above `.app-tabbar` on
  phones; a `bi-stars` + "Ask Accru AI" pill from `sm` up, icon-only circle on phones) on Habits,
  Finance and Chats once a provider is set (Chats has no "New chat" button of its own), plus
  the chat panel it opens: `agents/panel`, a Bootstrap offcanvas `#agent-panel` with a static backdrop, inside a fixed `#agent-panel-dock` holding a
  `.container` (a card on the container's right edge from `sm` up, full screen on phones). The
  dock is `data-turbo-permanent`, so the panel, its thread and Bootstrap's backdrop (which
  offcanvas puts in its parent) survive the page refresh; CSS locks body scroll while it's open.
  The panel must stay `position: fixed` (right-aligned by the container's `justify-content-end`,
  `right: auto`): Bootstrap hides any non-fixed open offcanvas on window resize, which includes
  the phone keyboard opening.
  `agent_panel_controller.js` shows the user's bubble on submit, scrolls, grows the textarea,
  clears the input on send (a 422 re-renders the typed text), sends on Enter from `sm` up
  through `requestSubmit(sendTarget)` so Turbo disables the button as on a click (Enter is
  skipped while it's disabled), puts a "New chat" divider before a message that starts a new
  conversation in a non-empty thread, and empties the thread and ends the conversation on
  close or the head's New chat button (resetting the composer's "Your answer…" placeholder,
  shown while a question is open). The head's All chats link hides the panel and visits
  Chats only once it's hidden (and not at all on Chats itself): navigating mid-animation
  races the permanent dock. `AgentsController#create` answers only with Turbo Streams, no toast: append
  `agents/reply` (the reply or an error, with chips for entries logged, changed or deleted) to
  `#agent-messages`, replace `#agent-status` and `#agent-composer` (with the
  `conversation_id`), and `refresh` when something changed or it asked (so Chats shows the
  waiting chat); a turn that neither changed
  anything nor asked is 422 and keeps the typed text.
- Specs never call a real API: they stub `DaybookAgent.chat` to return a real chat whose `ask`
  is faked (adding messages and running the tool); `spec/support/ruby_llm.rb` sets dummy keys
  so chats can be built.

## Admin panel

- `/admin` is for the one `is_admin` user (a model validation allows only one). Its controllers
  live in `app/controllers/admin/` (`Admin::`) and inherit from `AdminController`, which sets
  `layout "admin"` and answers 404 to everyone else (guests still go to sign-in), so the panel
  isn't revealed. Views are in `app/views/admin/`; the navbar shows a `bi-speedometer2` Admin
  button only to the admin.
- The `admin` layout has its own head like the others (`daybook-layout` `admin`) and is full
  width, not `.container`: a sticky `.admin-sidebar` (Users, Agent requests, Back to Daybook)
  beside `.admin-main`, turning into a top strip below `md`. Its styles are `.admin-*` in
  `layouts/admin.css`; data tables are `.table.db-table` inside a `.card.db-card`.
- Users (`/admin`, `Admin::UsersController#index`) lists accounts newest first (then by id, so
  pages are stable), 50 a page, with
  "Last active" from `last_active_at` (there's no last-login record).
- Agent requests (`Admin::AgentRequestsController`) groups by conversation:
  `Admin::AgentRequests.call(from:, to:, provider:)` returns `{ from:, to:, provider:,
  conversations: [{ id:, at:, user:, provider:, message:, reply:, turns:, input_tokens:,
  output_tokens:, cost:, failed: }], totals: { conversations:, turns:, input_tokens:,
  output_tokens:, cost: } }`, counting each conversation on the day it started. Each row is
  `Admin::Conversation.call(conversation)`, which sums its follow-ups; `show` reuses it for its
  totals and lists every turn. A sum's `cost` is nil (shown "—") when any cost in it is nil,
  so an unpriced model never reads as free. `from`/`to` default to today.
- It only reads data the privacy policy already says the Daybook team can see; any admin
  action that changes a user's data needs a privacy policy and terms check first.

## Error reporting

- Instead of Sentry, `config/initializers/error_reporting.rb` subscribes `Errors::Subscriber` to
  `Rails.error` (production only). It passes unhandled errors to `Errors::Report`, which keeps one
  `ErrorReport` row per fingerprint (class + first backtrace line under `Rails.root/app`) with an `occurrences`
  count, and emails support@accruett.com (`ErrorMailer#reported`, text only) at most once an hour
  per fingerprint. The message is never stored (it can quote emails or entries); only the class,
  backtrace and context are. Errors Rails answers with a non-500 status, and any with an
  `action_mailer/` backtrace frame (so a failing mail can't report itself), are ignored.
- Only `action`, `method`, `path` (no query) and `request_id` are kept as context, set in
  the `ErrorContext` concern (a `prepend_before_action`, so it also covers authentication
  failures), included by `ApplicationController` and `McpController`; never params or user details. Rails 8.1 puts the whole
  controller in the reported context, so `Errors::Report` slices it. Jobs have only a `source`.
  The API doesn't set context yet.
- `Errors::Cleanup` (daily, `config/recurring.yml`; `bin/rails errors:cleanup`) deletes reports
  not seen for 30 days, as the privacy policy says. Read them in the console; there's no admin page.

## API (mobile)

- Routes under `namespace :api { namespace :v1 }` → `/api/v1/...`; controllers in `app/controllers/api/v1/`, module `Api::V1`.
- API controllers inherit from an `Api::V1::BaseController < ActionController::API`, **not** `ApplicationController`: its `allow_browser versions: :modern` returns 406 to the mobile app's non-browser user agent, and its cookie/redirect-based `Authentication` concern and CSRF checks don't apply to a native client.
- The mobile app is first-party, so it won't use the MCP OAuth flow; its token scheme, JSON rendering approach (jbuilder vs serializers) and error response shape are **not decided yet** — ask before implementing any of them.
- Always respond with JSON and correct HTTP statuses (401, 404, 422) — never redirect or render HTML.
- No CORS gem needed for the native app; only add `rack-cors` if a browser client on another origin is introduced.
- Cover endpoints with request specs in `spec/requests/api/v1/`.

## Conventions

- Views are HAML (generators default to it); keep the existing `.erb` mailer views as-is.
- Max line length is 100 for both Ruby (rubocop, omakase base) and HAML (haml-lint).
- No Node/JS build: JS via importmap, Bootstrap + Bootstrap Icons are vendored files in `vendor/assets` and `vendor/javascript`. Don't add yarn/npm/cssbundling.
- App time zone is Mumbai and weeks start on Monday — use `Time.zone`/`Date.current`, never `Time.now`/`Date.today`.
- `strong_migrations` is enabled; write migrations that pass its safety checks.
- Web auth is Rails 8 built-in authentication (`Authentication` concern, `Current`, `Session`; signed `session_id` cookie), not Devise.
  `resume_session` calls `Session#mark_used`, which touches `updated_at` at most once a day, and
  `Sessions::Cleanup` (daily, `config/recurring.yml`) deletes sessions unused for 30 days, as
  the privacy policy promises.
- `users.last_active_at` survives that cleanup: `User#mark_active` touches it at most once a
  day, from `Session#mark_used`, `start_new_session_for` and `McpController#authenticate` (so
  people who only log through an AI app count as active). It's `nil` for users from before it.
- Models carry annotaterb schema comments; run `bundle exec annotaterb models` after migrations.

## Code style

Write the plainest Rails code that works; every line must be easy to follow on first read.

- Add an action to the existing controller for that area (e.g. `RegistrationsController#choice`)
  rather than a new controller for one or two actions.

- Read models and services return plain Hashes (see `Finance::Month`, `Habits::Week`) — no
  `Data.define`/`Struct` value objects or small query-method wrappers around the data.
- Use associations and scopes (`user.entries.finance`) over manual joins.
- Use plain multi-line `if`/`elsif`; no `if … then` one-liner chains or stacked endless methods.
- No memoization, lookup hashes, or guards for cases that can't happen. If a guard or
  transaction is needed, say why in the plan.
- No code comments in new code; name things so they don't need one.
- A service growing past ~40 lines is a signal to stop and check with the user.

## Workflow

- Plan before coding, for every change (refactors and small fixes too): first post a short
  plan — the files to change, any return value written out as a literal Hash, open questions,
  and what's left out — and wait for approval before editing anything. Then, before handing over, re-read the diff and simplify anything that
  would need explaining.
- For every change, add or update specs and run `bundle exec rspec` (plus `bin/rubocop`) before calling it done.
- For every change, check whether the privacy policy (`app/views/privacy/`) or terms of use
  (`app/views/terms/`) need updating: what we collect, store, show, share or send to third
  parties (AI providers, connected apps, AWS), what a connected app or Accru AI can do,
  retention, account features and anything they promise. Say in the plan which one changes or
  that neither does; if one changes, bump its "Last updated" date and keep the copy that repeats
  it (consent scope text, marketing page) in step.
- Leave branching, commits and PRs to the user — don't create branches, commit, or open PRs unless explicitly asked.
- After finishing a major task (new feature, domain model, architectural decision, new convention
  or tooling change), update this CLAUDE.md to reflect it — add new conventions, revise anything
  that changed, and remove what's no longer true. Keep it to durable guidance, not a changelog.
