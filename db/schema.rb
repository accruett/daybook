# This file is auto-generated from the current state of the database. Instead
# of editing this file, please use the migrations feature of Active Record to
# incrementally modify your database, and then regenerate this schema definition.
#
# This file is the source Rails uses to define your schema when running `bin/rails
# db:schema:load`. When creating a new database, `bin/rails db:schema:load` tends to
# be faster and is potentially less error prone than running all of your
# migrations from scratch. Old migrations may fail to apply correctly if those
# migrations use external dependencies or application code.
#
# It's strongly recommended that you check this file into your version control system.

ActiveRecord::Schema[8.1].define(version: 2026_11_08_194326) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "pg_catalog.plpgsql"

  create_table "agent_requests", force: :cascade do |t|
    t.bigint "user_id"
    t.string "provider", null: false
    t.string "model"
    t.text "message"
    t.text "reply"
    t.jsonb "transcript"
    t.integer "input_tokens"
    t.integer "output_tokens"
    t.decimal "cost", precision: 12, scale: 8
    t.string "error"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "conversation_id"
    t.integer "credits", default: 0, null: false
    t.boolean "asked", default: false, null: false
    t.index ["conversation_id"], name: "index_agent_requests_on_conversation_id"
    t.index ["user_id", "created_at"], name: "index_agent_requests_on_user_id_and_created_at"
    t.index ["user_id"], name: "index_agent_requests_on_user_id"
  end

  create_table "announcements", force: :cascade do |t|
    t.string "title", null: false
    t.text "body", null: false
    t.datetime "starts_at", null: false
    t.datetime "ends_at", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["starts_at", "ends_at"], name: "index_announcements_on_starts_at_and_ends_at"
  end

  create_table "budgets", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.date "month", null: false
    t.decimal "amount", precision: 12, scale: 2, null: false
    t.jsonb "categories", default: {}, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["user_id", "month"], name: "index_budgets_on_user_id_and_month", unique: true
  end

  create_table "entries", force: :cascade do |t|
    t.bigint "tracker_subscription_id", null: false
    t.date "logged_on", null: false
    t.jsonb "data", default: {}, null: false
    t.text "note"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "source", default: "web", null: false
    t.bigint "source_id"
    t.index ["tracker_subscription_id", "logged_on"], name: "index_entries_on_tracker_subscription_id_and_logged_on"
    t.check_constraint "jsonb_typeof(data) = 'object'::text", name: "entries_data_is_object"
    t.check_constraint "source::text = ANY (ARRAY['web'::character varying, 'mcp'::character varying, 'agent'::character varying]::text[])", name: "entries_source_valid"
  end

  create_table "error_reports", force: :cascade do |t|
    t.string "fingerprint", null: false
    t.string "exception_class", null: false
    t.text "backtrace"
    t.string "source"
    t.jsonb "context", default: {}, null: false
    t.integer "occurrences", default: 1, null: false
    t.datetime "first_seen_at", null: false
    t.datetime "last_seen_at", null: false
    t.datetime "notified_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["fingerprint"], name: "index_error_reports_on_fingerprint", unique: true
    t.index ["last_seen_at"], name: "index_error_reports_on_last_seen_at"
  end

  create_table "oauth_access_grants", force: :cascade do |t|
    t.bigint "resource_owner_id", null: false
    t.bigint "application_id", null: false
    t.string "token", null: false
    t.integer "expires_in", null: false
    t.text "redirect_uri", null: false
    t.string "scopes", default: "", null: false
    t.string "code_challenge"
    t.string "code_challenge_method"
    t.datetime "created_at", null: false
    t.datetime "revoked_at"
    t.index ["application_id"], name: "index_oauth_access_grants_on_application_id"
    t.index ["resource_owner_id"], name: "index_oauth_access_grants_on_resource_owner_id"
    t.index ["token"], name: "index_oauth_access_grants_on_token", unique: true
  end

  create_table "oauth_access_tokens", force: :cascade do |t|
    t.bigint "resource_owner_id", null: false
    t.bigint "application_id", null: false
    t.string "token", null: false
    t.string "refresh_token"
    t.integer "expires_in"
    t.string "scopes"
    t.string "previous_refresh_token", default: "", null: false
    t.datetime "created_at", null: false
    t.datetime "revoked_at"
    t.datetime "connected_at", default: -> { "CURRENT_TIMESTAMP" }, null: false
    t.index ["application_id"], name: "index_oauth_access_tokens_on_application_id"
    t.index ["refresh_token"], name: "index_oauth_access_tokens_on_refresh_token", unique: true
    t.index ["resource_owner_id"], name: "index_oauth_access_tokens_on_resource_owner_id"
    t.index ["token"], name: "index_oauth_access_tokens_on_token", unique: true
  end

  create_table "oauth_applications", force: :cascade do |t|
    t.string "name", null: false
    t.string "uid", null: false
    t.string "secret"
    t.text "redirect_uri", null: false
    t.string "scopes", default: "", null: false
    t.boolean "confidential", default: true, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["uid"], name: "index_oauth_applications_on_uid", unique: true
  end

  create_table "recovery_codes", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.string "code_digest", null: false
    t.datetime "used_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["code_digest"], name: "index_recovery_codes_on_code_digest", unique: true
    t.index ["user_id"], name: "index_recovery_codes_on_user_id"
  end

  create_table "sessions", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.string "ip_address"
    t.string "user_agent"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["user_id"], name: "index_sessions_on_user_id"
  end

  create_table "tracker_subscriptions", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.bigint "tracker_id", null: false
    t.boolean "active", default: true, null: false
    t.date "started_on", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["tracker_id"], name: "index_tracker_subscriptions_on_tracker_id"
    t.index ["user_id", "tracker_id"], name: "index_tracker_subscriptions_on_user_id_and_tracker_id", unique: true
  end

  create_table "trackers", force: :cascade do |t|
    t.bigint "user_id"
    t.string "key", null: false
    t.string "name", null: false
    t.text "description"
    t.string "section", default: "habit", null: false
    t.string "icon", null: false
    t.string "color", null: false
    t.integer "position", default: 0, null: false
    t.jsonb "fields", default: [], null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "suggestion"
    t.jsonb "reminders", default: [], null: false
    t.index ["user_id", "key"], name: "index_trackers_on_user_id_and_key", unique: true, nulls_not_distinct: true
    t.check_constraint "color::text = ANY (ARRAY['green'::character varying::text, 'blue'::character varying::text, 'violet'::character varying::text, 'orange'::character varying::text, 'red'::character varying::text, 'teal'::character varying::text])", name: "trackers_color_valid"
    t.check_constraint "jsonb_typeof(fields) = 'array'::text", name: "trackers_fields_is_array"
    t.check_constraint "section::text = ANY (ARRAY['habit'::character varying::text, 'finance'::character varying::text])", name: "trackers_section_valid"
  end

  create_table "users", force: :cascade do |t|
    t.string "name", null: false
    t.string "email_address"
    t.string "password_digest", null: false
    t.datetime "email_confirmed_at"
    t.boolean "is_admin", default: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "ai_provider"
    t.datetime "last_active_at"
    t.string "username"
    t.datetime "recovery_codes_saved_at"
    t.jsonb "getting_started", default: {}, null: false
    t.boolean "reminders_on", default: false, null: false
    t.index ["email_address"], name: "index_users_on_email_address", unique: true
    t.index ["last_active_at"], name: "index_users_on_last_active_at"
    t.index ["username"], name: "index_users_on_username", unique: true
    t.check_constraint "num_nonnulls(email_address, username) = 1", name: "users_email_or_username"
  end

  add_foreign_key "agent_requests", "agent_requests", column: "conversation_id"
  add_foreign_key "agent_requests", "users"
  add_foreign_key "budgets", "users"
  add_foreign_key "entries", "tracker_subscriptions"
  add_foreign_key "oauth_access_grants", "oauth_applications", column: "application_id"
  add_foreign_key "oauth_access_grants", "users", column: "resource_owner_id"
  add_foreign_key "oauth_access_tokens", "oauth_applications", column: "application_id"
  add_foreign_key "oauth_access_tokens", "users", column: "resource_owner_id"
  add_foreign_key "recovery_codes", "users"
  add_foreign_key "sessions", "users"
  add_foreign_key "tracker_subscriptions", "trackers"
  add_foreign_key "tracker_subscriptions", "users"
  add_foreign_key "trackers", "users"
end
