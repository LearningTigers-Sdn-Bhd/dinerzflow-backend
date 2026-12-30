# frozen_string_literal: true

module Api
  module V2
    module Pos
      class PromotionsController < BaseController
        # Every till needs the times, because it must know the price without internet too.
        before_action :authorize_manager!, except: :index

        def index
          render_success(data: @restaurant.pos_promotions.order(:id).map { |promotion| payload(promotion) })
        end

        def create
          render_success(data: payload(@restaurant.pos_promotions.create!(promotion_params)), status: :created)
        end

        def update
          promotion = @restaurant.pos_promotions.find(params[:id])
          promotion.update!(promotion_params)
          render_success(data: payload(promotion))
        end

        def destroy
          promotion = @restaurant.pos_promotions.find(params[:id])
          promotion.destroy!
          render_success(data: { id: promotion.id, deleted: true })
        end

        private

        def promotion_params
          params.permit(:name, :percent_off, :enabled, :pos_category_id, :starts_at, :ends_at, :valid_from, :valid_until, days: [])
        end

        def payload(promotion)
          promotion.slice(:id, :name, :percent_off, :enabled, :pos_category_id, :days, :starts_at, :ends_at, :valid_from, :valid_until)
                   .merge(is_on_now: promotion.on?(Time.current.in_time_zone(@restaurant.timezone)))
        end
      end
    end
  end
end
