# frozen_string_literal: true

class Api::V2::Vouchers::VoucherBatchSerializer < Api::V2::BaseSerializer
  attributes :event_message, :scope

  attribute :id do |batch|
    batch.public_id
  end

  attribute :restaurant_id do |batch|
    batch.restaurant.public_id
  end

  attribute :voucher_codes do |batch|
    batch.vouchers.map(&:code)
  end

  attribute :customer_count do |batch|
    batch.customers.size
  end

  attribute :customers do |batch, params|
    next nil unless params && params[:include_details]

    batch.customers.map do |customer|
      {
        id: customer.public_id,
        name: customer.name,
        phone: customer.phone,
        email: customer.email,
        age: customer.age,
        gender: customer.gender,
        custom_labels: customer.customer_labels.map { |label| { id: label.custom_label_id, name: label.custom_label.label, value: label.value } }
      }
    end
  end

  attribute :vouchers do |batch, params|
    next nil unless params && params[:include_details]

    batch.vouchers.map do |voucher|
      {
        id: voucher.public_id,
        name: voucher.name,
        code: voucher.code
      }
    end
  end

  timestamp_attributes :created_at, :updated_at
end
