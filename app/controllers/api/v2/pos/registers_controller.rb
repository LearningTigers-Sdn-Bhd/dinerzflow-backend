# frozen_string_literal: true

module Api
  module V2
    module Pos
      class RegistersController < BaseController
        before_action :authorize_manager!, except: :index

        def index
          registers = @restaurant.pos_registers.order(:id).to_a
          # A new restaurant has one till without anyone setting it up.
          registers = [ @restaurant.pos_registers.create_or_find_by!(name: PosRegister::DEFAULT_NAME) ] if registers.empty?
          open_ids = @restaurant.pos_shifts.open.pluck(:pos_register_id)
          render_success(data: registers.map { |register| payload(register, open_ids) })
        end

        def create
          register = @restaurant.pos_registers.create!(params.permit(:name))
          render_success(data: payload(register, []), status: :created)
        end

        def update
          register = @restaurant.pos_registers.find(params[:id])
          register.update!(params.permit(:name))
          render_success(data: payload(register, @restaurant.pos_shifts.open.pluck(:pos_register_id)))
        end

        def destroy
          register = @restaurant.pos_registers.find(params[:id])
          return render_error(message: "This till has shifts, so its history must stay") unless register.destroy

          render_success(data: { id: register.id, deleted: true })
        end

        private

        def payload(register, open_ids)
          { id: register.id, name: register.name, has_open_shift: open_ids.include?(register.id) }
        end
      end
    end
  end
end
