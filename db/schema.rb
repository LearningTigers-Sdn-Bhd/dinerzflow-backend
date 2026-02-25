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

ActiveRecord::Schema[8.1].define(version: 2026_02_24_100002) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "pg_catalog.plpgsql"

  create_table "premise_users", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.bigint "premise_id", null: false
    t.integer "role", default: 0, null: false
    t.datetime "updated_at", null: false
    t.bigint "user_id", null: false
    t.index ["premise_id", "user_id"], name: "index_premise_users_on_premise_id_and_user_id", unique: true
    t.index ["premise_id"], name: "index_premise_users_on_premise_id"
    t.index ["user_id"], name: "index_premise_users_on_user_id"
  end

  create_table "premises", force: :cascade do |t|
    t.boolean "active_status", default: true, null: false
    t.datetime "created_at", null: false
    t.datetime "deleted_at"
    t.text "description"
    t.string "name", null: false
    t.boolean "payment_status", default: false, null: false
    t.uuid "public_id", default: -> { "gen_random_uuid()" }, null: false
    t.string "slug", null: false
    t.datetime "updated_at", null: false
    t.string "webhook_url"
    t.index ["deleted_at"], name: "index_premises_on_deleted_at"
    t.index ["public_id"], name: "index_premises_on_public_id", unique: true
    t.index ["slug"], name: "index_premises_on_slug", unique: true
  end

  create_table "user_sessions", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.datetime "expires_at", null: false
    t.string "ip_address"
    t.datetime "last_active_at", null: false
    t.string "token", null: false
    t.datetime "updated_at", null: false
    t.string "user_agent"
    t.bigint "user_id", null: false
    t.index ["token"], name: "index_user_sessions_on_token", unique: true
    t.index ["user_id"], name: "index_user_sessions_on_user_id"
  end

  create_table "users", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.string "email", default: "", null: false
    t.string "encrypted_password", default: "", null: false
    t.string "jti"
    t.string "name"
    t.string "phone_number"
    t.datetime "remember_created_at"
    t.datetime "reset_password_sent_at"
    t.string "reset_password_token"
    t.integer "role", default: 0, null: false
    t.datetime "updated_at", null: false
    t.index ["email"], name: "index_users_on_email", unique: true
    t.index ["reset_password_token"], name: "index_users_on_reset_password_token", unique: true
  end

  add_foreign_key "premise_users", "premises"
  add_foreign_key "premise_users", "users"
  add_foreign_key "user_sessions", "users"
end
