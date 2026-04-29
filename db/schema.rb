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

ActiveRecord::Schema[8.1].define(version: 2026_04_29_011744) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "pg_catalog.plpgsql"

  create_table "active_storage_attachments", force: :cascade do |t|
    t.bigint "blob_id", null: false
    t.datetime "created_at", null: false
    t.string "name", null: false
    t.bigint "record_id", null: false
    t.string "record_type", null: false
    t.index ["blob_id"], name: "index_active_storage_attachments_on_blob_id"
    t.index ["record_type", "record_id", "name", "blob_id"], name: "index_active_storage_attachments_uniqueness", unique: true
  end

  create_table "active_storage_blobs", force: :cascade do |t|
    t.bigint "byte_size", null: false
    t.string "checksum"
    t.string "content_type"
    t.datetime "created_at", null: false
    t.string "filename", null: false
    t.string "key", null: false
    t.text "metadata"
    t.string "service_name", null: false
    t.index ["key"], name: "index_active_storage_blobs_on_key", unique: true
  end

  create_table "active_storage_variant_records", force: :cascade do |t|
    t.bigint "blob_id", null: false
    t.string "variation_digest", null: false
    t.index ["blob_id", "variation_digest"], name: "index_active_storage_variant_records_uniqueness", unique: true
  end

  create_table "api_keys", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.datetime "expired_at"
    t.string "key_prefix", null: false
    t.datetime "last_used_at"
    t.string "name", null: false
    t.string "token_digest", null: false
    t.text "token_encrypted", null: false
    t.datetime "updated_at", null: false
    t.bigint "user_id", null: false
    t.index ["token_digest"], name: "index_api_keys_on_token_digest", unique: true
    t.index ["user_id"], name: "index_api_keys_on_user_id"
  end

  create_table "custom_labels", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.string "label", null: false
    t.string "payload", null: false
    t.bigint "restaurant_id", null: false
    t.datetime "updated_at", null: false
    t.index ["restaurant_id", "payload"], name: "index_custom_labels_on_restaurant_id_and_payload", unique: true
    t.index ["restaurant_id"], name: "index_custom_labels_on_restaurant_id"
  end

  create_table "customer_labels", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.bigint "custom_label_id", null: false
    t.bigint "customer_id", null: false
    t.datetime "updated_at", null: false
    t.string "value"
    t.index ["custom_label_id", "customer_id"], name: "index_customer_labels_on_custom_label_id_and_customer_id", unique: true
    t.index ["custom_label_id"], name: "index_customer_labels_on_custom_label_id"
    t.index ["customer_id"], name: "index_customer_labels_on_customer_id"
  end

  create_table "customer_logs", force: :cascade do |t|
    t.text "action_description"
    t.string "action_name", null: false
    t.datetime "created_at", default: -> { "CURRENT_TIMESTAMP" }, null: false
    t.bigint "customer_id", null: false
    t.index ["customer_id"], name: "index_customer_logs_on_customer_id"
  end

  create_table "customer_loyalty_point_transactions", force: :cascade do |t|
    t.datetime "created_at", default: -> { "CURRENT_TIMESTAMP" }, null: false
    t.bigint "customer_id", null: false
    t.jsonb "metadata", default: {}, null: false
    t.text "note"
    t.integer "points", null: false
    t.string "reference_id", null: false
    t.bigint "source_id"
    t.string "source_type"
    t.string "transaction_type", null: false
    t.index ["customer_id"], name: "index_customer_loyalty_point_transactions_on_customer_id"
    t.index ["reference_id"], name: "index_customer_loyalty_point_transactions_on_reference_id", unique: true
    t.index ["source_type", "source_id"], name: "index_customer_loyalty_point_transactions_on_source"
    t.index ["transaction_type"], name: "index_customer_loyalty_point_transactions_on_transaction_type"
  end

  create_table "customer_loyalty_points", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.integer "current_points", default: 0, null: false
    t.bigint "customer_id", null: false
    t.integer "lifetime_earned_points", default: 0, null: false
    t.integer "lifetime_expired_points", default: 0, null: false
    t.integer "lifetime_redeemed_points", default: 0, null: false
    t.datetime "updated_at", null: false
    t.index ["customer_id"], name: "index_customer_loyalty_points_on_customer_id", unique: true
  end

  create_table "customer_reviews", force: :cascade do |t|
    t.datetime "completed_at", default: -> { "CURRENT_TIMESTAMP" }, null: false
    t.datetime "created_at", null: false
    t.bigint "customer_id", null: false
    t.text "message"
    t.text "proof_img_url"
    t.integer "star"
    t.datetime "updated_at", null: false
    t.index ["customer_id", "completed_at", "created_at"], name: "idx_customer_reviews_customer_and_timestamps"
    t.index ["customer_id"], name: "index_customer_reviews_on_customer_id"
    t.check_constraint "star IS NULL OR star >= 1 AND star <= 5", name: "customer_reviews_star_range"
  end

  create_table "customer_spreadsheet_exports", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.string "filename"
    t.bigint "restaurant_id", null: false
    t.datetime "updated_at", null: false
    t.index ["restaurant_id"], name: "index_customer_spreadsheet_exports_on_restaurant_id"
  end

  create_table "customer_synced_ids", force: :cascade do |t|
    t.string "brand_name", null: false
    t.datetime "created_at", null: false
    t.bigint "customer_id", null: false
    t.string "external_id", null: false
    t.jsonb "metadata", default: {}, null: false
    t.datetime "updated_at", null: false
    t.index ["brand_name", "external_id"], name: "index_customer_synced_ids_on_brand_name_and_external_id", unique: true
    t.index ["customer_id", "brand_name"], name: "index_customer_synced_ids_on_customer_id_and_brand_name", unique: true
    t.index ["customer_id"], name: "index_customer_synced_ids_on_customer_id"
  end

  create_table "customer_voucher_redemptions", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.bigint "customer_voucher_id", null: false
    t.decimal "discounted_transaction_amount", precision: 10, scale: 2
    t.decimal "final_transaction_amount", precision: 10, scale: 2
    t.decimal "original_transaction_amount", precision: 10, scale: 2
    t.datetime "redeemed_at", default: -> { "CURRENT_TIMESTAMP" }, null: false
    t.bigint "redeemer_id"
    t.datetime "updated_at", null: false
    t.index ["customer_voucher_id"], name: "index_customer_voucher_redemptions_on_customer_voucher_id"
    t.index ["redeemed_at"], name: "index_customer_voucher_redemptions_on_redeemed_at"
    t.index ["redeemer_id"], name: "index_customer_voucher_redemptions_on_redeemer_id"
  end

  create_table "customer_vouchers", force: :cascade do |t|
    t.string "code", null: false
    t.datetime "created_at", null: false
    t.bigint "customer_id", null: false
    t.datetime "distributed_at", default: -> { "CURRENT_TIMESTAMP" }, null: false
    t.string "lifecycle_state", default: "active", null: false
    t.jsonb "pos_metadata", default: {}, null: false
    t.uuid "public_id", default: -> { "gen_random_uuid()" }, null: false
    t.datetime "updated_at", null: false
    t.bigint "voucher_id", null: false
    t.index "((pos_metadata ->> 'loyverse_discount_id'::text))", name: "index_customer_vouchers_on_loyverse_discount_id_pending", where: "((lifecycle_state)::text = 'pending_pos'::text)"
    t.index ["code"], name: "index_customer_vouchers_on_code", unique: true
    t.index ["customer_id", "voucher_id"], name: "index_customer_vouchers_on_customer_id_and_voucher_id", unique: true
    t.index ["customer_id"], name: "index_customer_vouchers_on_customer_id"
    t.index ["lifecycle_state"], name: "index_customer_vouchers_on_lifecycle_state"
    t.index ["pos_metadata"], name: "index_customer_vouchers_on_pos_metadata", using: :gin
    t.index ["public_id"], name: "index_customer_vouchers_on_public_id", unique: true
    t.index ["voucher_id"], name: "index_customer_vouchers_on_voucher_id"
  end

  create_table "customers", force: :cascade do |t|
    t.integer "age"
    t.date "birth_date"
    t.datetime "created_at", null: false
    t.datetime "deleted_at"
    t.string "email"
    t.string "gender"
    t.string "lifecycle_state", default: "active", null: false
    t.string "name", null: false
    t.string "phone"
    t.uuid "public_id", default: -> { "gen_random_uuid()" }, null: false
    t.bigint "restaurant_id", null: false
    t.datetime "updated_at", null: false
    t.index ["deleted_at"], name: "index_customers_on_deleted_at"
    t.index ["lifecycle_state"], name: "index_customers_on_lifecycle_state"
    t.index ["phone"], name: "index_customers_on_phone"
    t.index ["public_id"], name: "index_customers_on_public_id", unique: true
    t.index ["restaurant_id", "email"], name: "index_customers_on_restaurant_id_and_email", unique: true, where: "(email IS NOT NULL)"
    t.index ["restaurant_id"], name: "index_customers_on_restaurant_id"
  end

  create_table "reservation_tables", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.bigint "reservation_id", null: false
    t.bigint "table_id", null: false
    t.datetime "updated_at", null: false
    t.index ["reservation_id"], name: "index_reservation_tables_on_reservation_id"
    t.index ["table_id"], name: "index_reservation_tables_on_table_id"
  end

  create_table "reservations", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.bigint "customer_id", null: false
    t.datetime "end_time", null: false
    t.text "notes"
    t.integer "party_size", null: false
    t.uuid "public_id", default: -> { "gen_random_uuid()" }, null: false
    t.datetime "start_time", null: false
    t.integer "status", default: 0, null: false
    t.datetime "updated_at", null: false
    t.index ["customer_id"], name: "index_reservations_on_customer_id"
    t.index ["public_id"], name: "index_reservations_on_public_id", unique: true
  end

  create_table "restaurant_features", force: :cascade do |t|
    t.jsonb "config", default: {}, null: false
    t.datetime "created_at", null: false
    t.integer "feature", null: false
    t.boolean "is_enabled", default: true, null: false
    t.bigint "restaurant_id", null: false
    t.datetime "updated_at", null: false
    t.index ["restaurant_id", "feature"], name: "index_restaurant_features_on_restaurant_id_and_feature", unique: true
    t.index ["restaurant_id"], name: "index_restaurant_features_on_restaurant_id"
  end

  create_table "restaurant_recommendations", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.integer "media_type", default: 0, null: false
    t.text "message"
    t.string "name", null: false
    t.string "public_id", null: false
    t.bigint "restaurant_id", null: false
    t.integer "send_order", null: false
    t.datetime "updated_at", null: false
    t.index ["media_type"], name: "index_restaurant_recommendations_on_media_type"
    t.index ["public_id"], name: "index_restaurant_recommendations_on_public_id", unique: true
    t.index ["restaurant_id", "send_order"], name: "idx_restaurant_recommendations_restaurant_send_order", unique: true
    t.index ["restaurant_id"], name: "index_restaurant_recommendations_on_restaurant_id"
    t.check_constraint "send_order > 0", name: "restaurant_recommendations_send_order_positive"
  end

  create_table "restaurant_users", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.bigint "restaurant_id", null: false
    t.integer "role", default: 0, null: false
    t.datetime "updated_at", null: false
    t.bigint "user_id", null: false
    t.index ["restaurant_id", "user_id"], name: "index_restaurant_users_on_restaurant_id_and_user_id", unique: true
    t.index ["restaurant_id"], name: "index_restaurant_users_on_restaurant_id"
    t.index ["user_id"], name: "index_restaurant_users_on_user_id"
  end

  create_table "restaurants", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.datetime "deleted_at"
    t.text "description"
    t.string "lifecycle_state", default: "active", null: false
    t.string "name", null: false
    t.boolean "payment_status", default: false, null: false
    t.uuid "public_id", default: -> { "gen_random_uuid()" }, null: false
    t.string "slug", null: false
    t.string "timezone", default: "Asia/Kuala_Lumpur", null: false
    t.datetime "updated_at", null: false
    t.index ["deleted_at"], name: "index_restaurants_on_deleted_at"
    t.index ["lifecycle_state"], name: "index_restaurants_on_lifecycle_state"
    t.index ["public_id"], name: "index_restaurants_on_public_id", unique: true
    t.index ["slug"], name: "index_restaurants_on_slug", unique: true
  end

  create_table "sections", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.integer "height", default: 600, null: false
    t.string "name", null: false
    t.uuid "public_id", default: -> { "gen_random_uuid()" }, null: false
    t.bigint "restaurant_id", null: false
    t.datetime "updated_at", null: false
    t.integer "width", default: 800, null: false
    t.index ["public_id"], name: "index_sections_on_public_id", unique: true
    t.index ["restaurant_id"], name: "index_sections_on_restaurant_id"
  end

  create_table "tables", force: :cascade do |t|
    t.integer "capacity", null: false
    t.datetime "created_at", null: false
    t.boolean "maintenance_status", default: false, null: false
    t.float "pos_x", default: 0.0
    t.float "pos_y", default: 0.0
    t.bigint "section_id", null: false
    t.integer "shape", default: 0, null: false
    t.string "table_number", null: false
    t.datetime "updated_at", null: false
    t.index ["section_id"], name: "index_tables_on_section_id"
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

  create_table "voucher_batch_customers", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.bigint "customer_id", null: false
    t.datetime "updated_at", null: false
    t.bigint "voucher_batch_id", null: false
    t.index ["customer_id"], name: "index_voucher_batch_customers_on_customer_id"
    t.index ["voucher_batch_id"], name: "index_voucher_batch_customers_on_voucher_batch_id"
  end

  create_table "voucher_batch_vouchers", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "voucher_batch_id", null: false
    t.bigint "voucher_id", null: false
    t.index ["voucher_batch_id"], name: "index_voucher_batch_vouchers_on_voucher_batch_id"
    t.index ["voucher_id"], name: "index_voucher_batch_vouchers_on_voucher_id"
  end

  create_table "voucher_batches", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.string "event_message"
    t.string "public_id"
    t.bigint "restaurant_id", null: false
    t.string "scope"
    t.datetime "updated_at", null: false
    t.index ["public_id"], name: "index_voucher_batches_on_public_id"
    t.index ["restaurant_id"], name: "index_voucher_batches_on_restaurant_id"
  end

  create_table "vouchers", force: :cascade do |t|
    t.string "code", null: false
    t.integer "count_limit"
    t.datetime "created_at", null: false
    t.datetime "deleted_at"
    t.text "description"
    t.boolean "is_limited", default: false, null: false
    t.boolean "is_public", default: false, null: false
    t.string "lifecycle_state", default: "active", null: false
    t.integer "max_redemption", default: 1, null: false
    t.string "name", null: false
    t.uuid "public_id", default: -> { "gen_random_uuid()" }, null: false
    t.bigint "restaurant_id", null: false
    t.datetime "updated_at", null: false
    t.datetime "valid_from"
    t.datetime "valid_until"
    t.decimal "value", precision: 10, scale: 2
    t.integer "voucher_type", default: 0, null: false
    t.index ["deleted_at"], name: "index_vouchers_on_deleted_at"
    t.index ["lifecycle_state"], name: "index_vouchers_on_lifecycle_state"
    t.index ["public_id"], name: "index_vouchers_on_public_id", unique: true
    t.index ["restaurant_id", "code"], name: "index_vouchers_on_restaurant_id_and_code", unique: true
    t.index ["restaurant_id"], name: "index_vouchers_on_restaurant_id"
  end

  create_table "webhook_integrations", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.integer "feature"
    t.bigint "restaurant_id", null: false
    t.datetime "updated_at", null: false
    t.string "webhook_url"
    t.index ["restaurant_id"], name: "index_webhook_integrations_on_restaurant_id"
  end

  add_foreign_key "active_storage_attachments", "active_storage_blobs", column: "blob_id"
  add_foreign_key "active_storage_variant_records", "active_storage_blobs", column: "blob_id"
  add_foreign_key "api_keys", "users"
  add_foreign_key "custom_labels", "restaurants"
  add_foreign_key "customer_labels", "custom_labels"
  add_foreign_key "customer_labels", "customers"
  add_foreign_key "customer_logs", "customers"
  add_foreign_key "customer_loyalty_point_transactions", "customers"
  add_foreign_key "customer_loyalty_points", "customers"
  add_foreign_key "customer_reviews", "customers", on_delete: :cascade
  add_foreign_key "customer_spreadsheet_exports", "restaurants"
  add_foreign_key "customer_synced_ids", "customers"
  add_foreign_key "customer_voucher_redemptions", "customer_vouchers"
  add_foreign_key "customer_voucher_redemptions", "users", column: "redeemer_id"
  add_foreign_key "customer_vouchers", "customers"
  add_foreign_key "customer_vouchers", "vouchers"
  add_foreign_key "customers", "restaurants"
  add_foreign_key "reservation_tables", "reservations"
  add_foreign_key "reservation_tables", "tables"
  add_foreign_key "reservations", "customers"
  add_foreign_key "restaurant_features", "restaurants"
  add_foreign_key "restaurant_recommendations", "restaurants"
  add_foreign_key "restaurant_users", "restaurants"
  add_foreign_key "restaurant_users", "users"
  add_foreign_key "sections", "restaurants"
  add_foreign_key "tables", "sections"
  add_foreign_key "user_sessions", "users"
  add_foreign_key "voucher_batch_customers", "customers"
  add_foreign_key "voucher_batch_customers", "voucher_batches"
  add_foreign_key "voucher_batch_vouchers", "voucher_batches"
  add_foreign_key "voucher_batch_vouchers", "vouchers"
  add_foreign_key "voucher_batches", "restaurants"
  add_foreign_key "vouchers", "restaurants"
  add_foreign_key "webhook_integrations", "restaurants"
end
