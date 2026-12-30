# frozen_string_literal: true

module Api
  module V2
    module Pos
      class ShiftsController < BaseController
        before_action :authorize_manager!, only: :index

        def index
          shifts = @restaurant.pos_shifts.includes(:pos_register, :opened_by, :closed_by, :pos_cash_movements).order(created_at: :desc)
          pagy, records = pagy(shifts, limit: 20)
          render_success(data: serialize(records), meta: pagy_metadata(pagy))
        end

        # data is null when the till is closed.
        def current
          shifts = @restaurant.pos_shifts.open
          shifts = shifts.where(pos_register_id: params[:register_id]) if params[:register_id].present?
          shift = shifts.first
          render_success(data: shift && serialize(shift))
        end

        def create
          shift = @restaurant.pos_shifts.create!(
            pos_register: register, opened_by: current_user, opening_cash: ::Pos::Money.parse(params[:opening_cash], "Opening cash")
          )
          render_success(data: serialize(shift), status: :created)
        rescue ActiveRecord::RecordNotUnique
          render_error(message: "A shift is already open on this till")
        end

        def close
          counted = ::Pos::Money.parse(params[:counted_cash], "Counted cash")
          shift = with_open_shift do |open_shift|
            open_shift.update!(
              expected_cash: open_shift.cash_in_drawer, counted_cash: counted, closed_by: current_user,
              closing_note: params[:closing_note].presence, closed_at: Time.current
            )
          end
          render_success(data: serialize(shift))
        end

        def movements
          amount = ::Pos::Money.parse(params[:amount], "Amount")
          shift = with_open_shift do |open_shift|
            key = params[:idempotency_key].presence
            # A retry after a lost answer must not move the cash twice.
            next if key && open_shift.pos_cash_movements.exists?(idempotency_key: key)

            open_shift.pos_cash_movements.create!(
              user: current_user, kind: params[:kind], amount: amount, reason: params[:reason], idempotency_key: key
            )
          end
          render_success(data: serialize(shift), status: :created)
        end

        private

        def register
          return @restaurant.pos_registers.find(params[:register_id]) if params[:register_id].present?

          @restaurant.pos_registers.order(:id).first ||
            @restaurant.pos_registers.create_or_find_by!(name: PosRegister::DEFAULT_NAME)
        end

        def with_open_shift
          shift = @restaurant.pos_shifts.find(params[:id])
          shift.with_lock do
            raise ::Pos::Error, "This shift is already closed." unless shift.open?

            yield shift
          end
          shift
        end

        # Cashiers count blind: only managers see what the drawer should hold.
        def serialize(shift)
          ShiftSerializer.new(shift, params: { show_expected: manager? }).serializable_hash
        end
      end
    end
  end
end
