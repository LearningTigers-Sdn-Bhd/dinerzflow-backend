# frozen_string_literal: true

class Api::V2::Pos::PaymentSerializer < Api::V2::BaseSerializer
  attributes :id, :payment_method, :amount, :rounding, :tip, :tendered, :change, :reference, :reason, :refund_of_id

  timestamp_attributes :created_at
end
