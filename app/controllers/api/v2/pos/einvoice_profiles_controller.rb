# frozen_string_literal: true

module Api
  module V2
    module Pos
      class EinvoiceProfilesController < BaseController
        before_action :authorize_manager!

        def show
          render_success(data: payload(profile))
        end

        def update
          attributes = params.permit(
            :enabled, :environment, :client_id, :client_secret, :legal_name, :tin, :registration_number, :sst_number,
            :msic_code, :business_activity, :email, :phone, :address, :city, :postcode, :state_code
          )
          # The secret is never sent to the browser, so an empty one means "keep it".
          attributes = attributes.except(:client_secret) if attributes[:client_secret].blank?
          attributes[:tin] = attributes[:tin].to_s.upcase.delete(" ") if attributes.key?(:tin)
          attributes[:phone] = ::Pos::Einvoicing.phone(attributes[:phone]) if attributes[:phone].present?
          profile.update!(attributes)
          render_success(data: payload(profile))
        end

        private

        def profile
          @profile ||= @restaurant.pos_einvoice_profile || @restaurant.build_pos_einvoice_profile
        end

        def payload(profile)
          {
            enabled: profile.enabled, environment: profile.environment, has_client_secret: profile.client_secret.present?,
            needs_own_einvoice: needs_own_einvoice,
            details: profile.slice(
              :client_id, :legal_name, :tin, :registration_number, :sst_number, :msic_code, :business_activity,
              :email, :phone, :address, :city, :postcode, :state_code
            )
          }
        end

        # Bills too big for the monthly summary that still have no e-invoice.
        def needs_own_einvoice
          @restaurant.pos_orders.paid.where(pos_einvoice_id: nil, closed_at: 2.months.ago..)
            .where("pos_orders.total > ?", ::Pos::Einvoicing::CONSOLIDATION_LIMIT)
            .order(:id).limit(50).pluck(:number)
        end
      end
    end
  end
end
