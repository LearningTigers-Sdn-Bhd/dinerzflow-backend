# frozen_string_literal: true

class Api::V2::Vouchers::VoucherRedemptionSerializer < Api::V2::BaseSerializer
  attributes :original_transaction_amount, :final_transaction_amount, :discounted_transaction_amount

  attribute :id do |redemption|
    redemption.id
  end

  attribute :customer_voucher_id do |redemption|
    redemption.customer_voucher.public_id
  end

  attribute :redeemer_id do |redemption|
    redemption.redeemer_id
  end

  timestamp_attributes :redeemed_at, :created_at, :updated_at
end
