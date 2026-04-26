# frozen_string_literal: true

class Api::V2::Vouchers::VoucherSerializer < Api::V2::BaseSerializer
  attributes :name, :code, :description, :voucher_type, :value, :lifecycle_state,
    :is_limited, :count_limit, :max_redemption, :is_public

  attribute :id do |voucher|
    voucher.public_id
  end

  attribute :restaurant_id do |voucher|
    voucher.restaurant.public_id
  end

  attribute :valid_from do |voucher|
    voucher.valid_from&.iso8601
  end

  attribute :valid_until do |voucher|
    voucher.valid_until&.iso8601
  end

  attribute :distributed_count do |voucher|
    voucher.customer_vouchers.count
  end

  attribute :available_count do |voucher|
    next nil unless voucher.is_limited? && voucher.count_limit

    [ voucher.count_limit - voucher.customer_vouchers.count, 0 ].max
  end

  attribute :image_url do |voucher, params|
    next nil unless voucher.image.attached?

    params ||= {}
    base_url = params[:base_url] || Alba.metadata[:base_url]
    base_url ? "#{base_url}#{Rails.application.routes.url_helpers.rails_blob_path(voucher.image, only_path: true)}" : nil
  end

  timestamp_attributes :created_at, :updated_at
end
