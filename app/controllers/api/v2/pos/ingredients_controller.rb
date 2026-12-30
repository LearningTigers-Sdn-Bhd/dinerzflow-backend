# frozen_string_literal: true

module Api
  module V2
    module Pos
      class IngredientsController < BaseController
        before_action :authorize_manager!
        before_action :set_ingredient, except: [ :index, :create ]

        def index
          render_success(data: serialize(@restaurant.pos_ingredients.order(:name)))
        end

        def create
          render_success(data: serialize(@restaurant.pos_ingredients.create!(ingredient_params)), status: :created)
        end

        def update
          @ingredient.update!(ingredient_params)
          render_success(data: serialize(@ingredient))
        end

        def destroy
          return render_error(message: "Take this ingredient out of the recipes first") unless @ingredient.destroy

          render_success(data: { id: @ingredient.id, deleted: true })
        end

        # Latest first.
        def movements
          movements = @ingredient.pos_stock_movements.includes(:user).order(id: :desc).limit(50)
          render_success(data: movements.map do |movement|
            {
              id: movement.id, kind: movement.kind, quantity: movement.quantity, unit_cost: movement.unit_cost,
              reason: movement.reason, user: movement.user&.name, created_at: movement.created_at.iso8601
            }
          end)
        end

        def adjust
          ::Pos::StockService.adjust(
            @ingredient, kind: params[:kind], quantity: params[:quantity], unit_cost: params[:unit_cost],
            reason: params[:reason], user: current_user
          )
          render_success(data: serialize(@ingredient), status: :created)
        end

        private

        def set_ingredient
          @ingredient = @restaurant.pos_ingredients.find(params[:id])
        end

        # Stock only moves through the ledger.
        def ingredient_params
          params.permit(:name, :unit, :low_stock_threshold)
        end

        def serialize(ingredients)
          IngredientSerializer.new(ingredients).serializable_hash
        end
      end
    end
  end
end
