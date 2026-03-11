# frozen_string_literal: true

module Api
  module V1
    module Restaurants
      module Reservations
        class SectionsController < BaseController
          before_action :set_restaurant
          before_action :set_section, only: [ :update, :destroy ]

          def index
            authorize Section, policy_class: ::Restaurants::SectionPolicy

            @sections = @restaurant.sections.includes(:tables)

            render_success(data: @sections.map { |s| section_payload(s) })
          end

          def create
            @section = @restaurant.sections.new(section_params)
            authorize @section, policy_class: ::Restaurants::SectionPolicy

            if @section.save
              render_success(data: section_payload(@section), status: :created)
            else
              render_error(errors: @section.errors.full_messages)
            end
          end

          def update
            authorize @section, policy_class: ::Restaurants::SectionPolicy

            if @section.update(section_params)
              render_success(data: section_payload(@section))
            else
              render_error(errors: @section.errors.full_messages)
            end
          end

          def destroy
            authorize @section, policy_class: ::Restaurants::SectionPolicy

            if @section.destroy
              render_success(message: "Section deleted successfully")
            else
              render_error(errors: @section.errors.full_messages)
            end
          end

          private

          def set_restaurant
            @restaurant = Restaurant.find_by(public_id: params[:restaurant_id]) ||
                          Restaurant.find_by(id: params[:restaurant_id])

            unless @restaurant
              render_error(message: "Restaurant not found", status: :not_found)
              return
            end
          end

          def set_section
            @section = @restaurant.sections.find_by(public_id: params[:id]) ||
                       @restaurant.sections.find_by(id: params[:id])

            unless @section
              render_error(message: "Section not found", status: :not_found)
              return
            end
          end

           def section_params
             params.require(:section).permit(:name, :width, :height)
           end

           def section_payload(section)
             {
               id: section.id,
               public_id: section.public_id,
               name: section.name,
               width: section.width,
               height: section.height,
               created_at: section.created_at,
               updated_at: section.updated_at,
               tables_count: section.tables.size
             }
           end
        end
      end
    end
  end
end
