# frozen_string_literal: true

class Api::V2::Pos::OrderSerializer < Api::V2::BaseSerializer
  attributes :number, :daily_number, :points_earned, :order_type, :status, :guests, :note, :discount_type, :discount_value, :discount_reason,
    :service_charge_rate, :tax_rate, :subtotal, :discount_amount, :service_charge_amount, :tax_amount, :total,
    :tip_amount, :paid_amount, :refunded_amount, :balance, :void_reason, :applied_keys

  attribute :id do |order|
    order.public_id
  end

  attribute :table do |order|
    order.table && { id: order.table.id, table_number: order.table.table_number }
  end

  attribute :customer do |order|
    order.customer && { id: order.customer.public_id, name: order.customer.name }
  end

  attribute :voucher_code do |order|
    order.customer_voucher&.code
  end

  attribute :einvoice do |order|
    order.pos_einvoice&.then { |einvoice| { status: einvoice.status, error: einvoice.error, share_url: einvoice.share_url } }
  end

  attribute :lines do |order|
    Api::V2::Pos::OrderLineSerializer.new(order.pos_order_lines).serializable_hash
  end

  attribute :payments do |order|
    Api::V2::Pos::PaymentSerializer.new(order.pos_payments).serializable_hash
  end

  timestamp_attributes :closed_at, :created_at
end
