# frozen_string_literal: true

module Api
  module V2
    module Pos
      class SuppliersController < BaseController
        before_action :authorize_manager!

        def index
          render_success(data: @restaurant.pos_suppliers.order(:name).map { |supplier| payload(supplier) })
        end

        def create
          render_success(data: payload(@restaurant.pos_suppliers.create!(supplier_params)), status: :created)
        end

        def update
          supplier = @restaurant.pos_suppliers.find(params[:id])
          supplier.update!(supplier_params)
          render_success(data: payload(supplier))
        end

        def destroy
          supplier = @restaurant.pos_suppliers.find(params[:id])
          return render_error(message: "This supplier has purchase orders, so it must stay") unless supplier.destroy

          render_success(data: { id: supplier.id, deleted: true })
        end

        private

        def supplier_params
          params.permit(:name, :phone, :email)
        end

        def payload(supplier)
          supplier.slice(:id, :name, :phone, :email)
        end
      end
    end
  end
end
