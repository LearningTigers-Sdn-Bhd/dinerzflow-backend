# frozen_string_literal: true

module Api
  module V2
    module Restaurants
      class CustomLabelsController < Api::V2::Restaurants::BaseController
        def index
          authorize @restaurant, :show?, policy_class: ::Restaurants::RestaurantPolicy
          render_success(data: Api::V2::Restaurants::CustomLabelSerializer.new(@restaurant.custom_labels.order(:created_at)).serializable_hash)
        end

        private

        def restaurant_scope_identifier
          params[:restaurant_id]
        end
      end
    end
  end
end
