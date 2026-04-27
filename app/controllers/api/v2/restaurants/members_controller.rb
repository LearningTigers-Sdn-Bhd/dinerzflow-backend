# frozen_string_literal: true

module Api
  module V2
    module Restaurants
      class MembersController < Api::V2::Restaurants::BaseController
        def create
          membership = nil

          ActiveRecord::Base.transaction do
            user = User.new(member_user_params)
            user.role = :member
            user.save!

            membership = RestaurantUser.new(
              restaurant: @restaurant,
              user: user,
              role: params[:role].presence || :member
            )
            authorize membership, policy_class: ::Restaurants::RestaurantUserPolicy
            membership.save!
          end

          render_success(
            data: Api::V2::Restaurants::RestaurantMembershipSerializer.new(RestaurantUser.includes(:user, :restaurant).find(membership.id)).serializable_hash,
            status: :created
          )
        rescue ActiveRecord::RecordInvalid => exception
          render_error(errors: exception.record.errors)
        end

        private

        def member_user_params
          p = params.key?(:user) ? params.require(:user) : params
          p.permit(:email, :password, :password_confirmation, :name, :phone_number)
        end

        def restaurant_scope_identifier
          params[:restaurant_id] || params[:id]
        end
      end
    end
  end
end
