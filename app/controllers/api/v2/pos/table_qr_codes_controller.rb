# frozen_string_literal: true

module Api
  module V2
    module Pos
      class TableQrCodesController < BaseController
        before_action :authorize_manager!

        def index
          render_success(data: tables.includes(:section).order("sections.name", :table_number).map { |table| payload(table) })
        end

        # Replaces the code, so printed copies and photos of the old one stop working.
        def update
          table = tables.find(params[:id])
          table.update!(qr_token: SecureRandom.uuid)
          render_success(data: payload(table))
        end

        private

        def tables
          Table.joins(:section).where(sections: { restaurant_id: @restaurant.id }).readonly(false)
        end

        def payload(table)
          { id: table.id, table_number: table.table_number, section: table.section.name, token: table.qr_token }
        end
      end
    end
  end
end
