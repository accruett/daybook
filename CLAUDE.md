# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Setup & commands

- `make setup` — bundle install, start Postgres via `docker compose`, `db:prepare`. Postgres runs in Docker on **port 5434** (not 5432); override with `DB_HOST`/`DB_PORT`/`DB_USERNAME`/`DB_PASSWORD`.
- `bin/dev` — run the server (not bare `bin/rails server`: Solid Queue runs inside Puma, so jobs would sit in the queue).
- `bin/ci` — full local check: rubocop, `haml-lint app/views`, bundler-audit, importmap audit, brakeman, then specs. `.github/workflows/ci.yml` runs the same checks with the same flags; change both together.
- `bundle exec rspec` / `bundle exec rspec spec/models/user_spec.rb:12` — tests (RSpec + FactoryBot + Faker + shoulda-matchers; no Minitest).
- Spec type inference is off: always pass `type: :request` / `type: :model` explicitly. Request specs get a `sign_in(user)` helper from `spec/support/authentication_helpers.rb` (factory password is `"password"`).

## Architecture

- This app serves two clients: the HAML web UI and a JSON API for an upcoming React Native mobile app.
- Business logic lives in `app/services/<Domain>/<Verb>.rb` (e.g. `Entries::Create`), called with `.call`. Web and API controllers stay thin and call the same services — never duplicate logic between them.
- Read models (`Habits::Week`, `Finance::Month`, `Finance::BudgetStatus`, `Agents::Credits`, …)
  return plain Hashes; read the service for its keys.

## Domain: trackers

- `Tracker` is a thing a user can log. `user_id` is null for the built-in catalogue and set for
  a user-made tracker; scope with `Tracker.available_to(user)`. `section` is `habit` or `finance`.
- `fields` jsonb is a list of `{ key, label, type, required, options }`, checked by
  `TrackerFieldsValidator` (types: duration, time, datetime, number, money, text, choice).
  Entries store values under each `key`, so **never rename a field key or a choice option**
  (options are stored as their display labels) once entries exist. A tracker's first field
  should be the value people say (it's shown as the main value).
- The built-in catalogue is `db/seeds/trackers.rb` (idempotent by `key`, `position` within a
  section); add or change built-ins there. Built-in habits are for a general, screen-heavy
  audience and require only the value people naturally say, so one sentence to an AI can log
  it. Each built-in has a `suggestion` sentence that gives every required value — keep it in
  step with required fields. Suggestions show only while `user.agent_on?` (except in Settings →
  Accru AI) and never on the week grid. An optional field the AI should fill in itself (Meals'
  protein and calories) is named in the description as one "an AI can estimate"; that phrase is
  what the agent instructions and MCP clients act on.
- `TrackerSubscription` is a user switching a tracker on. Switching off sets `active: false` —
  never delete the row. Go through `Trackers::Subscribe` / `Trackers::Unsubscribe`.
- Finance is opt-in and all-or-nothing (`Finance::Enable` / `Finance::Disable`,
  `user.finance_on?`), switched on the Finance page; Subscribe habits handles habits only.
- Finance stays at exactly three trackers (Income, Expense, Investment), matching left over =
  income − spent − invested. New needs become choice options, not trackers; transfers, loans
  and redemptions are out of scope. Amounts use `money` (app-wide ₹).
- `Budget`: one row per user per month (`month` is the 1st; unique index, no uniqueness
  validation), `amount` plus optional `categories` keyed by `Budget::CATEGORIES` (the Expense
  `category` options — keep them stable). `Finance::CopyBudget` carries the latest earlier
  budget into the current month only; browsing past months writes nothing. Save through
  `Finance::SetBudget`.

## Domain: reminders

- A built-in tracker's `reminders` jsonb (`db/seeds/trackers.rb`) lists `{ hour, text, wday,
  logged_with }`; `wday` makes it weekly, and `logged_with` narrows what counts as logged (a
  Meals reminder checks its own `meal` option). Keep to the send times 9am, 3pm and 9pm: more
  times mean more emails a day.
- Opt-in via `users.reminders_on`, switched in Settings → Notifications. `Reminders::Send` runs
  only at the send times (`config/recurring.yml`, in Asia/Kolkata, checked against the seeds) and
  sends one email per user listing what `Reminders::Due` finds, skipping what's
  already logged (a weekly reminder looks back 7 days) and users inactive for 14 days. `Due`
  knows nothing about email, so a later push channel can reuse it.
- Reminder emails carry tracker names and prompts, never logged values, and a one-click
  unsubscribe (`List-Unsubscribe`, signed token, no sign-in). Opening the link changes nothing;
  only the POST does, because mail scanners open links. No-email accounts get no reminders.

## Domain: entries

- `Entry` belongs to a `TrackerSubscription` (user > subscription > entries); reach them via
  `entry.user` / `entry.tracker` and `user.entries`. Many entries per tracker per day are allowed.
- `source` (`web`, `mcp`, `agent`; a new client adds its own) and `source_id` (the
  `AgentRequest` for `agent`) are set on create and never change.
- `logged_on` is loggable only when `subscription.loggable_on?(date)` (active, and
  `started_on..Date.current` for habits, any day up to today for finance). Checked on create
  and when an edit moves the entry to another day (`Entries::Update`'s `logged_on`, also in
  both `modify_entry` tools); other edits work on switched-off trackers. The day pager is for
  new habit entries; editing shows a date field. Moving an entry on the web places its
  datetime fields on the new day.
- The web form asks `datetime` fields for a time of day; `Entries::PlaceTimes` (web only) puts the
  last one on `logged_on` (on edit, the day of its stored value) and moves an earlier one back a
  day if it isn't before the next. Other clients must send full datetimes; the validator rejects
  a bare time.
- `data` jsonb holds canonical values: duration = integer minutes, time = `"HH:MM"`, datetime =
  ISO8601 with offset, number = numeric, money = numeric > 0 with ≤ 2 decimals, text ≤ 500
  chars, choice = one of `options`. `EntryDataValidator` enforces it (errors on
  `:"data.<key>"`). `note` ≤ 300 chars.
- Go through `Entries::Create` / `Entries::Update`; both run `Entries::CastData` (form input →
  canonical; canonical passes through, so the API reuses them). `Update` only touches what it's
  given: omitted keys/note keep their value, a submitted blank clears it.

## Web (HTML)

- Hotwire minimal: Turbo Drive default. Add Frames/Streams/Stimulus only when asked.
- Main nav is Habits · Finance · Chats; each section owns its own logging and on/off controls,
  so don't add a setup tab. Don't use "Today" as a page, nav or card label. Account-level pages
  become Settings tabs, not account-dropdown items.
- `/` is `habits#show` for everyone: Habits for signed-in users, `marketing/show` for guests
  (no redirect, no `/habits` URL). Other signed-in pages send guests to sign-in.
- New users get a Getting started checklist on Habits only (no tour, no separate page), from
  `Habits::GettingStarted`. Each step ticks itself off from existing data, never a manual tick;
  a new step needs a done rule like that. Skipping a step or the whole card goes in the
  `users.getting_started` jsonb (`"skipped_steps"` / `"skipped_at"`), no toast.
- Entry modal: Habits and Finance render `shared/entry_modal` (a `turbo_frame_tag
  "entry_modal"` inside Bootstrap `#entry-modal`, with `turbo_refreshes_with(method: :replace,
  scroll: :preserve)`). On success answer `turbo_stream.refresh(request_id: nil)` (a refresh with
  the page's own request id is ignored by Turbo).
- Vendored Bootstrap is a UMD build: use `window.bootstrap`, not ES imports. Reuse
  `popover_controller.js` for info popovers (`bs_trigger: "focus"` so taps work on phones).
- Every page starts with `.page-head`; back links always use `render "shared/back_link", path:,
  label:` (its ring-around-circle icon is intentional). Prev/next paging uses `.pager`.
- Every password field sits in an `.input-group` (`password-visibility` controller) with
  `render "shared/password_toggle", label:` after it; `field_error` stays outside the group.
- Failed form submits render with `status: :unprocessable_content`. Mark invalid fields with
  `field_class(record, attr)` / `field_error(record, attr)`.
- Every successful web action that changes data sets a `notice`; a turbo_stream response
  appends the toast itself (`turbo_stream.append("toasts", partial: "shared/toast", locals: {
  type:, message: })`). `#toasts` is `data-turbo-permanent`; don't mark toasts
  `data-turbo-temporary`. Signed-out layouts use inline alerts, no toasts.
- A redirect that crosses layouts (e.g. sign-out) loses the flash; submit those forms with
  `form: { data: { turbo: false } }`.
- Layouts: `application`, `auth`, `marketing`, `admin`. Each keeps its **own full `<head>` on
  purpose** — don't extract a shared head partial — and a distinct `daybook-layout` meta with
  `data-turbo-track="reload"` (keep it when adding layouts). A partial only one layout uses lives
  in `layouts/<layout>/`; `shared/` is for multi-use partials; a feature's partials stay in its folder.
- Announcements are `Announcement` rows created from the console (no admin page).
- Marketing page: product previews are static HAML using the app's real classes, marked
  `inert`. Below `lg` the hero is a carousel (`marketing/slides/`, `slides_controller.js`), one
  way to log per slide with its own short timeline; add a slide with one entry in the list in
  `marketing/_slides` plus a source partial. It doesn't depend on the `lg` stage
  (`marketing/hero/`), so a copy change touches both, and slides can replace the stage by dropping
  `d-lg-none`. Keep copy minimal (visual first). AI is optional: name "Claude, ChatGPT or another AI
  app", never only those two; keep "Daybook sends nothing to an AI unless you choose to" true by
  making any new AI feature opt-in. Copy says "type" or "ask", never "say" (no voice input).
- Privacy policy (`/privacy`, `app/views/privacy/`, India DPDP Act) and terms (`/terms`,
  `app/views/terms/`): update them (and their "Last updated" date) whenever what we collect,
  store, share or send to third parties changes. Changes are announced by email, or an
  announcement for no-email accounts. Pricing (`/pricing`): nothing is charged yet; before
  charging, update pricing and terms (refund terms included).

## Styling & theme

- Brand: "Daybook by Accruett" ("by Accruett" smaller muted `.brand-by`, never accent). Tagline
  "Every day, accounted for."; descriptor "A daily log for habits and finance." Say "finance",
  not "money". The MCP server description uses only the descriptor; tool responses carry no
  branding. Static error pages in `public/` are self-contained (inline CSS).
- Look is "Ocean" (Sage style), Plus Jakarta Sans vendored. All colours are `--db-*` tokens in
  `app/assets/stylesheets/application.css`, mapped onto Bootstrap's `--bs-*` vars; prefer
  Bootstrap utilities and these tokens over new hard-coded colours.
- Every Bootstrap var overridden in the light token block must also be overridden in the
  `[data-bs-theme="dark"]` block — the light block also matches `:root`, so a missing dark
  override leaks light values into dark mode.
- Theme choice is a `theme` cookie (no cookie = System); each layout's inline head script is the
  only place that sets `data-bs-theme`.
- A tracker's colour is its `tint-*` class; anything standing for a tracker uses that tint.
- Phones use a 93.75% root size, so size things in `rem`. Real inputs stay 16px on phones (iOS
  zoom). Form fields are one compact size everywhere; don't add per-page sizes.

## CSS components

- Stylesheets: `application.css` (tokens, base, `tint-*`), `components/` (one file per
  component, its phone `@media` beside it) and `layouts/`. Propshaft loads them sorted by path.
- Classes are generic, never named after a page (no `.finance-*`, `.habits-*`, `.chat-*`). Ours
  start with `db-` and sit on the Bootstrap class they extend; button variants follow `btn-*`.
  Use Bootstrap utilities before adding a class. Only public layouts keep `.auth-*` /
  `.marketing-*` (and admin `.admin-*`).
- Anything card-like is a `.card` with a `db-card*` modifier, never a hand-made box; a one-off
  tweak is an inline `style` setting `--bs-card-*` vars (with `-# haml-lint:disable
  InlineStyles`). Check `components/` for an existing class before adding one.
- Similar things share one surface: a list (a day's entries, a finance tab) is one `.db-card`
  with `.list-group.list-group-flush.db-list` rows, not a card per item; `db-card-group` gives
  it a grey header strip. Totals sit together in a `db-card-tint` card. Page heads have no card.

## Email

- Production sends through AWS SES SMTP (`ap-south-1`) with plain Action Mailer `:smtp`.
  Credentials `ses.smtp_username` / `ses.smtp_password` are SES "IAM SMTP credentials"
  (username starts `AKIA`), not IAM access keys or "Mail Manager SMTP" credentials.
- From `Daybook by Accruett <no-reply@accruett.com>`. HTML emails use `layouts/mailer` with
  copied hex colours (no CSS variables); main action in `shared/email_button`.
- Always send with `deliver_later`. Development uses `letter_opener`. `MailDeliveryJob` retries
  transient SMTP errors; failed jobs show on `/admin/failed_jobs` (email errors can't be emailed).
- Anything that sends an email on request (reset, confirmation) is limited per email address,
  not only per IP, and answers the same way when limited.

## Deployment

- Kamal to one 1 GB Lightsail box (Ubuntu, 2 GB swap) at `https://daybook.accruett.com`; image
  built locally from git `HEAD` (commit before deploying), local registry, `kamal-proxy` for
  SSL. **Don't run SSH or `kamal` commands yourself** — hand them to the user.
- Postgres is the `daybook-db` accessory (`postgres:17`); the app's database is
  `daybook_app_production`. `daybook_production` belongs to a retired app — leave it alone.
- Solid Queue and Solid Cache each have their own database (`test.rb` overrides them). The queue
  database's `max_connections: 5` must grow if worker `threads` in `config/queue.yml` grow.
  Recurring tasks are in `config/recurring.yml` (checked by `spec/config/recurring_spec.rb`).
- Accru AI runs inside the web request by choice (no job). Production runs Puma in single mode
  (no `WEB_CONCURRENCY`) × 5 threads to fit 1 GB; more workers need a bigger box. kamal-proxy
  `response_timeout` and Thruster `HTTP_WRITE_TIMEOUT` stay equal and above the longest Accru AI
  turn (checked in `spec/config/deploy_spec.rb`).
- `bin/docker-entrypoint` runs `db:prepare` then `db:seed`, so catalogue changes ship with a deploy.
- Production credentials are `config/credentials/production.yml.enc`; export
  `DAYBOOK_DATABASE_PASSWORD` before running Kamal.
- Backups (`Backups::Dump`, nightly): the image's `pg_dump` must match Postgres 17's major
  version; the S3 IAM user may only create new keys (`If-None-Match: *`). See `docs/backups.md`.
- Logs must not hold secrets or personal content: add new sensitive params to
  `filter_parameters` (checked in `spec/config/filter_parameter_logging_spec.rb`);
  `active_job.log_arguments` stays off.

## MCP server (AI connectors)

- `/mcp` runs in Rails: `McpController < ActionController::API`, official `mcp` gem, stateless
  JSON transport, `server_context: { user: }`. Rate limited to 60/min per user.
- Tools live in `app/tools/mcp/<name>_tool.rb` (`Mcp::` module), are listed in
  `McpController#server`, stay thin and call the same services as the web. Return failures as
  `MCP::Tool::Response.new(…, error: true)` with text the AI can act on. Specs go through
  `tools/call` in `spec/tools/mcp/` (shared `"MCP client"` context); auth and protocol in
  `spec/requests/mcp_spec.rb`.
- MCP and agent tools name trackers by `key` (`tracker_key`), never database id.
- Tools: `list_trackers`, `list_entries` (≤ 14 days), `log_entry`, `modify_entry`,
  `delete_entry`. The consent scope text, Connected apps subtitle, privacy policy and terms all
  say what a connected app can do; keep them in step when a tool adds an ability.
- OAuth 2.1 via Doorkeeper 5.x: authorization code + PKCE S256, single scope `mcp`, 1-hour
  access tokens, rotated refresh tokens. A connection lasts 90 days from consent (not last
  refresh); one live connection per client. We add RFC 8414/9728 metadata
  (`WellKnownController`, must match the initializer) and dynamic registration. OAuth web pages
  go under `Oauth::`.

## Settings

- Tabs are separate pages under `namespace :settings` (Account, Connected apps, Accru AI,
  Notifications), each starting with `render "settings/header", tab:, subtitle:` (tab passed
  explicitly so failed PATCHes land right). Add a tab by adding its link there; no Bootstrap JS tabs.
- Account features go on `/settings/account`, controllers under `Settings::Account::`, services
  under `Accounts::`. Its `show` has strict locals (`user:`, `delete_attempts_left:`) that every
  rendering controller passes.
- When we start storing something new about a user, add it to `Accounts::Export` (the privacy
  policy points to it). Email can't be changed.
- Password change, reset (`Accounts::ResetPassword`, which also confirms the email) and recovery
  sign out other sessions and revoke OAuth tokens. Account deletion
  is immediate; `agent_requests` are kept anonymised, and support is emailed the user id.

## No-email accounts

- An account has either an email or a `username`, never both. The UI says "No-email account",
  never "anonymous"; code says `no_email`. A no-email user can never add an email, and the
  username and name can't change.
- No email means no email paths: skip email notices for them; announcements take their place.
- Recovery codes are stored as SHA-256 digests; plaintext exists only in
  `Accounts::GenerateRecoveryCodes` (and the session during signup).
- Both sign-up forms include `SignUpProtection`: Turnstile (fails open if Cloudflare is
  unreachable, blank token refused) and at most 3 sign-ups per IP a day.

## AI agent (Accru AI)

- A built-in agent that logs, changes and deletes entries from a typed sentence. Code says
  "agent"; UI says "Accru AI" (never "Accru" alone), introduced as "Daybook's built-in AI agent,
  powered by the AI you choose". Its button uses `bi-stars`, never a provider logo.
- Opt-in via `users.ai_provider` (`anthropic` / `openai` / `gemini`, null = off), with Daybook's
  own keys. Each provider's name, model, icon, `credits` and `pricing` live in
  `AgentRequest::PROVIDERS`; when a model or price changes, update `pricing` too (else `cost`
  is nil). Check model IDs against the provider's docs (ruby_llm's registry lags).
- Built on `ruby_llm`: **one agent**, `DaybookAgent < RubyLLM::Agent` (`app/agents/`,
  instructions in `app/prompts/daybook_agent/`). A new ability is a new tool plus a line in its
  instructions, not a new agent. Agent tools are `RubyLLM::Tool`s in `app/tools/agents/`,
  separate from MCP tools but calling the same services; recoverable failures return
  `{ error: "…" }`. `Agents::Ask` is the entry point.
- Credits: limits are decided only in `user.monthly_agent_credits` / `daily_agent_credits`
  (same for every free account). Follow-ups cost 0 and failed requests are refunded. Spending is
  checked under `user.with_lock`.
- Cost per message is bounded, not metered: at most `AgentRequest::MAX_TOOL_CALLS` tool calls
  (past the cap `Agents::Ask` stops the turn, keeps the credit and leaves no conversation
  open), and agent tools that return lists stay capped (`list_entries` ≤ 30 entries).
- A conversation continues only when the turn called `ask_user`, and only the user's one open
  conversation can be resumed (`user.open_agent_conversation`, max
  `AgentRequest::MAX_FOLLOW_UPS`); any other id starts a new paid one.
- What's sent to the provider (message, tracker names and fields, earlier turns, up to 14 days
  of entries; never name or email) is described in the privacy policy's "Accru AI" section and
  Settings → Accru AI's "What's sent" card; update both if it changes. `Agents::Cleanup` clears
  request text after 30 days.
- Specs never call a real API: stub `DaybookAgent.chat` with a real chat whose `ask` is faked.
- Evals (`bin/rails evals:run`, `lib/evals/`, `docs/evals.md`) score the real agent on
  `evals/cases.yml` by comparing the entries left in the database. They make paid calls: never run
  them without the user's OK, and keep them out of `bin/ci`. When the agent's instructions, tools
  or models change, suggest a run before and after. A new ability needs new cases, with made-up
  sentences only (the repo is public).

## Admin panel

- `/admin` is for the one `is_admin` user; controllers in `app/controllers/admin/` inherit
  `AdminController`, which answers 404 to everyone else. Own `admin` layout and `.admin-*` styles.
- It only reads data the privacy policy says the team can see; any admin action that changes a
  user's data needs a privacy policy and terms check first.

## Error reporting

- No Sentry: `Errors::Subscriber` → `Errors::Report` keeps one `ErrorReport` per fingerprint
  and emails support at most hourly. Never store the error message, params or user details —
  only class, backtrace and `action`/`method`/`path`/`request_id` (from `ErrorContext`).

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
- Retention promised by the privacy policy is enforced by daily tasks in `config/recurring.yml`
  (sessions unused 30 days, agent text after 30 days, error reports, abandoned no-email accounts,
  OAuth cleanup); keep them in step with the policy.
- Models carry annotaterb schema comments; run `bundle exec annotaterb models` after migrations.

## System specs

- Only for journeys that need a browser: Turbo Frames/Streams, Bootstrap modals and offcanvas,
  Stimulus, cookies set by JS. Edge cases, validations and permissions stay in request specs;
  2–5 journeys per feature, plus a failure path only when the failure is itself JS-driven.
- One file per feature in `spec/system/`, `type: :system`. All config lives in
  `spec/support/system.rb` (headless Chrome 1400×900, `HEADLESS=0` shows the browser,
  `enable_aria_label`, `disable_animation`, `default_normalize_ws`, Chrome's leaked-password
  popup off — it swallows clicks after signing in with `"password"`); keep Capybara's 2 s wait.
- `sign_in(user)` goes through the login page. Set up state with FactoryBot, not by clicking
  through screens the spec isn't about.
- Find things as a user does: label, link/button text, `aria-label`, heading text. CSS only to
  scope with `within` (e.g. `within "#entry-modal"`); no XPath or `data-test` attributes. If
  something can't be found by name, give it an accessible name in the view.
- Follow every action with a waiting matcher on what the user sees (`have_text`, `have_css`,
  `have_current_path`, `have_no_*`). Never `sleep`, never compare `page.text`/`all(…).count`
  in Ruby, never put `has_*?` in an `if`.
- Assert on the page. Check the database only after a page matcher has shown the request
  finished.
- Confirm dialogs: `accept_confirm { … }` / `dismiss_confirm { … }`.
- Dates relative to `Date.current`; no `travel_to` (the browser's clock doesn't move).
- Never reach external services: stub at our service (`Turnstile::Verify`, `DaybookAgent.chat`);
  the test server runs in the same process, so stubs apply.
- A flaky spec gets its missing wait fixed — no retry gems, no longer waits.
- On failure Rails saves a screenshot and HTML to `tmp/capybara`; CI uploads them as the
  `screenshots` artifact. Debug with `HEADLESS=0` and `binding.irb`.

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
  Don't record what the code already shows (Hash keys, page layouts, class lists, timings).
