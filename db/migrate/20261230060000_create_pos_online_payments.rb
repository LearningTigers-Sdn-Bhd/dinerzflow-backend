# frozen_string_literal: true

class CreatePosOnlinePayments < ActiveRecord::Migration[8.1]
  def change
    create_table :pos_payment_profiles do |t|
      t.references :restaurant, null: false, foreign_key: true, index: { unique: true }
      t.boolean :enabled, null: false, default: false
      t.string :key_id
      # Encrypted.
      t.string :key_secret
      t.string :webhook_secret
      # Part of the webhook address, so Curlec's message finds the restaurant.
      t.uuid :webhook_token, null: false, default: -> { "gen_random_uuid()" }, index: { unique: true }
      t.timestamps
    end

    create_table :pos_online_payments do |t|
      t.uuid :public_id, null: false, default: -> { "gen_random_uuid()" }, index: { unique: true }
      t.references :restaurant, null: false, foreign_key: true
      t.references :pos_order, null: false, foreign_key: { on_delete: :cascade }
      t.references :pos_register, foreign_key: { on_delete: :nullify }
      # Blank when the diner started it.
      t.references :user, foreign_key: { on_delete: :nullify }
      t.integer :status, null: false, default: 0
      t.decimal :amount, precision: 10, scale: 2, null: false
      t.string :link_id, index: { unique: true }
      t.string :url
      t.string :gateway_payment_id
      t.string :gateway_method
      t.string :error
      t.datetime :expires_at, null: false
      t.timestamps
      t.index [ :status, :expires_at ]
      t.check_constraint "amount > 0", name: "pos_online_payments_amount_positive"
    end
  end
end
