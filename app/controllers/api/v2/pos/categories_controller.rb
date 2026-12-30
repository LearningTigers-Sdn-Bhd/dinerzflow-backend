# frozen_string_literal: true

module Api
  module V2
    module Pos
      class CategoriesController < BaseController
        before_action :authorize_manager!, except: :index

        def index
          categories = @restaurant.pos_categories.includes(pos_items: [ :pos_recipe_lines, { image_attachment: :blob } ]).order(:position, :id)
          render_success(data: CategorySerializer.new(categories, params: { base_url: request.base_url, pricing: ::Pos::Pricing.new(@restaurant) }).serializable_hash)
        end

        def create
          category = @restaurant.pos_categories.create!(category_params)
          render_success(data: CategorySerializer.new(category).serializable_hash, status: :created)
        end

        def update
          category = @restaurant.pos_categories.find(params[:id])
          category.update!(category_params)
          render_success(data: CategorySerializer.new(category).serializable_hash)
        end

        def destroy
          category = @restaurant.pos_categories.find(params[:id])
          return render_error(message: "Move or delete the items in this category first") unless category.destroy

          render_success(data: { id: category.id, deleted: true })
        end

        private

        def category_params
          params.permit(:name, :position, :station, :starts_at, :ends_at, translations: PosItem::LANGUAGES)
        end
      end
    end
  end
end
