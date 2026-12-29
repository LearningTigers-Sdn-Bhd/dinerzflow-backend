# frozen_string_literal: true

module Api
  module V2
    module Pos
      class EinvoicesController < BaseController
        before_action :authorize_manager!, except: :create
        before_action :set_einvoice, only: [ :refresh, :cancel, :resend ]

        def index
          render_paginated(
            @restaurant.pos_einvoices.includes(:pos_order, :notes, restaurant: :pos_einvoice_profile).order(id: :desc),
            each_serializer: EinvoiceSerializer, limit: 20
          )
        end

        def create
          order = @restaurant.pos_orders.find_by!(public_id: params[:order_id])
          render_einvoice(service.issue(order, params.permit(buyer: ::Pos::Einvoicing::Service::BUYER_FIELDS).fetch(:buyer, {})), status: :created)
        end

        # month is YYYY-MM.
        def consolidate
          month = Date.strptime(params[:month].to_s, "%Y-%m")
          render_success(data: EinvoiceSerializer.new(service.consolidate(month)).serializable_hash, status: :created)
        rescue Date::Error
          render_error(message: "Invalid month. Use YYYY-MM")
        end

        def refresh
          service.refresh(@einvoice) if @einvoice.status_pending? || @einvoice.status_submitted?
          render_einvoice(@einvoice)
        end

        def cancel
          service.cancel(@einvoice, params[:reason])
          render_einvoice(@einvoice)
        end

        def resend
          service.resend(@einvoice)
          render_einvoice(@einvoice)
        end

        private

        def set_einvoice
          @einvoice = @restaurant.pos_einvoices.find(params[:id])
        end

        def service
          @service ||= ::Pos::Einvoicing::Service.new(@restaurant)
        end

        def render_einvoice(einvoice, status: :ok)
          render_success(data: EinvoiceSerializer.new(einvoice).serializable_hash, status: status)
        end
      end
    end
  end
end
