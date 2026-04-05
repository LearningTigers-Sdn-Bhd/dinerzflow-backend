# frozen_string_literal: true

class AddImageToVouchers < ActiveRecord::Migration[8.1]
  def change
    # Voucher model already has has_many :images (polymorphic)
    # But we want to ensure it works like User (has_one :image)
    # The imageable pattern is already in place, so no schema change is strictly needed for images themselves
    # as the 'images' table handles the reference.
    # However, if we wanted to add an image_token directly, we could, but let's stick to the polymorphic pattern.
    # We will just use this migration for any other missed fields if any.
  end
end
