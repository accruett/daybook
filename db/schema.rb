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

ActiveRecord::Schema[8.1].define(version: 2026_10_09_074239) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "pg_catalog.plpgsql"

  create_table "entries", force: :cascade do |t|
    t.bigint "tracker_subscription_id", null: false
    t.date "logged_on", null: false
    t.jsonb "data", default: {}, null: false
    t.text "note"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["tracker_subscription_id", "logged_on"], name: "index_entries_on_tracker_subscription_id_and_logged_on"
    t.check_constraint "jsonb_typeof(data) = 'object'::text", name: "entries_data_is_object"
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
    t.index ["user_id", "key"], name: "index_trackers_on_user_id_and_key", unique: true, nulls_not_distinct: true
    t.check_constraint "color::text = ANY (ARRAY['green'::character varying::text, 'blue'::character varying::text, 'violet'::character varying::text, 'orange'::character varying::text, 'red'::character varying::text, 'teal'::character varying::text])", name: "trackers_color_valid"
    t.check_constraint "jsonb_typeof(fields) = 'array'::text", name: "trackers_fields_is_array"
    t.check_constraint "section::text = ANY (ARRAY['habit'::character varying::text, 'finance'::character varying::text])", name: "trackers_section_valid"
  end

  create_table "users", force: :cascade do |t|
    t.string "name", null: false
    t.string "email_address", null: false
    t.string "password_digest", null: false
    t.datetime "email_confirmed_at"
    t.boolean "is_admin", default: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["email_address"], name: "index_users_on_email_address", unique: true
  end

  add_foreign_key "entries", "tracker_subscriptions"
  add_foreign_key "sessions", "users"
  add_foreign_key "tracker_subscriptions", "trackers"
  add_foreign_key "tracker_subscriptions", "users"
  add_foreign_key "trackers", "users"
end
