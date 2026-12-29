# frozen_string_literal: true

class Api::V2::Pos::EinvoiceSerializer < Api::V2::BaseSerializer
  attributes :id, :kind, :status, :internal_id, :uuid, :amount, :error, :share_url

  attribute :order_number do |einvoice|
    einvoice.pos_order&.number
  end

  attribute :buyer_name do |einvoice|
    einvoice.buyer&.dig("name")
  end

  attribute :period do |einvoice|
    einvoice.period&.strftime("%Y-%m")
  end

  attribute :can_cancel do |einvoice|
    einvoice.cancellable?
  end

  timestamp_attributes :created_at, :validated_at
end
