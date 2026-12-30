# frozen_string_literal: true

class Api::V2::Pos::ShiftSerializer < Api::V2::BaseSerializer
  attributes :id, :opening_cash, :counted_cash, :closing_note

  attribute :register do |shift|
    { id: shift.pos_register_id, name: shift.pos_register.name }
  end

  attribute :opened_by do |shift|
    shift.opened_by.name
  end

  attribute :closed_by do |shift|
    shift.closed_by&.name
  end

  attribute :expected_cash, if: proc { params[:show_expected] } do |shift|
    shift.expected_cash || shift.cash_in_drawer
  end

  attribute :variance, if: proc { params[:show_expected] } do |shift|
    shift.variance
  end

  # Cashiers do not get the cash total, because it gives away what the drawer should hold.
  attribute :payments do |shift|
    shift.payment_totals.reject { |row| row[:payment_method] == "cash" && !params[:show_expected] }
  end

  attribute :movements do |shift|
    shift.pos_cash_movements.sort_by(&:id).map do |movement|
      { id: movement.id, kind: movement.kind, amount: movement.amount, reason: movement.reason }
    end
  end

  timestamp_attributes :created_at, :closed_at
end
