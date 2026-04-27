# frozen_string_literal: true

class Api::V2::Vouchers::CustomerVoucherSerializer < Api::V2::BaseSerializer
  attributes :code, :distributed_at

  attribute :id do |customer_voucher|
    customer_voucher.public_id
  end

  attribute :customer_id do |customer_voucher|
    customer_voucher.customer.public_id
  end

  attribute :voucher_id do |customer_voucher|
    customer_voucher.voucher.public_id
  end

  attribute :available_redemptions do |customer_voucher|
    customer_voucher.available_redemptions
  end

  attribute :redeemed_at do |customer_voucher|
    customer_voucher.redeemed_at&.iso8601
  end

  attribute :voucher do |customer_voucher|
    {
      id: customer_voucher.voucher.public_id,
      name: customer_voucher.voucher.name,
      code: customer_voucher.voucher.code,
      voucher_type: customer_voucher.voucher.voucher_type,
      value: customer_voucher.voucher.value,
      description: customer_voucher.voucher.description,
      valid_until: customer_voucher.voucher.valid_until&.iso8601
    }
  end

  timestamp_attributes :created_at, :updated_at
end
