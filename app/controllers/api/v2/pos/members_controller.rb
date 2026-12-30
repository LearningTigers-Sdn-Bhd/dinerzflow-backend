# frozen_string_literal: true

module Api
  module V2
    module Pos
      # Only an exact phone number finds a member, so a cashier cannot browse the customer list.
      class MembersController < BaseController
        def show
          member = service.find(params[:phone])
          render_success(data: member && payload(member))
        end

        def create
          render_success(data: payload(service.register(phone: params[:phone], name: params[:name])), status: :created)
        end

        private

        def service
          ::Pos::MemberService.new(@restaurant)
        end

        def payload(member)
          { id: member.public_id, name: member.name, points: member.reload.customer_loyalty_point&.current_points.to_i }
        end
      end
    end
  end
end
