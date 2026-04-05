# frozen_string_literal: true

class AddIsPublicToVouchers < ActiveRecord::Migration[8.1]
  def change
    add_column :vouchers, :is_public, :boolean, default: false, null: false
  end
end
