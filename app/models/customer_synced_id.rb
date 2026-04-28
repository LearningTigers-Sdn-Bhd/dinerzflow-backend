# frozen_string_literal: true

class CustomerSyncedId < ApplicationRecord
  belongs_to :customer

  validates :brand_name, presence: true
  validates :external_id, presence: true
  validates :brand_name, uniqueness: { scope: :customer_id, message: "already has a synced ID for this customer" }
  validates :external_id, uniqueness: { scope: :brand_name, message: "already mapped to another customer for this brand" }

  SUPPORTED_BRANDS = %w[loyverse eats365 ai-order-pos xilnex].freeze
  validates :brand_name, inclusion: { in: SUPPORTED_BRANDS }
end
