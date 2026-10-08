# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Setup & commands

- `make setup` — bundle install, start Postgres via `docker compose`, `db:prepare`. Postgres runs in Docker on **port 5434** (not 5432); override with `DB_HOST`/`DB_PORT`/`DB_USERNAME`/`DB_PASSWORD`.
- `bin/dev` — run the server.
- `bin/ci` — full local check: rubocop, `haml-lint app/views`, bundler-audit, importmap audit, brakeman, then specs.
- `bundle exec rspec` / `bundle exec rspec spec/models/user_spec.rb:12` — tests (RSpec + FactoryBot + Faker + shoulda-matchers; no Minitest).

## Architecture

- This app serves two clients: the HAML web UI and a JSON API for an upcoming React Native mobile app.
- Business logic lives in `app/services/<Domain>/<Verb>.rb` (e.g. `Entries::Create`), called with `.call`. Web and API controllers stay thin and call the same services — never duplicate logic between them.

## Web (HTML)

- Hotwire minimal: Turbo Drive default. Add Frames/Streams/Stimulus only when asked.
- Failed form submits render with `status: :unprocessable_entity`.

## API (mobile)

- Routes under `namespace :api { namespace :v1 }` → `/api/v1/...`; controllers in `app/controllers/api/v1/`, module `Api::V1`.
- API controllers inherit from an `Api::V1::BaseController < ActionController::API`, **not** `ApplicationController`: its `allow_browser versions: :modern` returns 406 to the mobile app's non-browser user agent, and its cookie/redirect-based `Authentication` concern and CSRF checks don't apply to a native client.
- API auth (token scheme), JSON rendering approach (jbuilder vs serializers) and error response shape are **not decided yet** — ask before implementing any of them.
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
- Models carry annotaterb schema comments; run `bundle exec annotaterb models` after migrations.

## Workflow

- For every change, add or update specs and run `bundle exec rspec` (plus `bin/rubocop`) before calling it done.
- Leave branching, commits and PRs to the user — don't create branches, commit, or open PRs unless explicitly asked.
