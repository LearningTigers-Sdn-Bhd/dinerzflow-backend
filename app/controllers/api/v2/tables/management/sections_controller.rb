# frozen_string_literal: true

module Api
  module V2
    module Tables
      module Management
        class SectionsController < Api::V2::Tables::BaseController
          before_action :set_restaurant
          before_action :set_section, only: [ :update, :destroy ]

          def index
            authorize Section, policy_class: ::Restaurants::SectionPolicy
            sections = @restaurant.sections.includes(:tables)
            render_success(data: Api::V2::Tables::SectionSerializer.new(sections).serializable_hash)
          end

          def create
            section = @restaurant.sections.new(section_params)
            authorize section, policy_class: ::Restaurants::SectionPolicy

            if section.save
              render_success(data: Api::V2::Tables::SectionSerializer.new(section).serializable_hash, status: :created)
            else
              render_error(errors: section.errors)
            end
          end

          def update
            authorize @section, policy_class: ::Restaurants::SectionPolicy

            if @section.update(section_params)
              render_success(data: Api::V2::Tables::SectionSerializer.new(@section).serializable_hash)
            else
              render_error(errors: @section.errors)
            end
          end

          def destroy
            authorize @section, policy_class: ::Restaurants::SectionPolicy
            @section.destroy!
            render_success(data: { id: @section.public_id, deleted: true })
          end

          private

          def set_restaurant
            require_restaurant!
          end

          def set_section
            @section = @restaurant.sections.find_by!(public_id: params[:id])
          end

          def section_params
            p = params.key?(:section) ? params.require(:section) : params
            p.permit(:name, :width, :height)
          end
        end
      end
    end
  end
end
