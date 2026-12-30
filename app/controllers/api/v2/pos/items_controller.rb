# frozen_string_literal: true

module Api
  module V2
    module Pos
      class ItemsController < BaseController
        before_action :authorize_manager!, except: :availability

        def create
          item = @restaurant.pos_items.new
          save(item)
          render_item(item, status: :created)
        end

        def update
          item = @restaurant.pos_items.find(params[:id])
          save(item)
          render_item(item)
        end

        # Any staff can mark a dish sold out during service.
        def availability
          item = @restaurant.pos_items.find(params[:id])
          item.update!(is_available: params[:is_available].to_s == "true")
          render_item(item)
        end

        def image
          item = @restaurant.pos_items.find(params[:id])
          file = params[:image]
          return render_error(message: "Choose a photo") unless file.is_a?(ActionDispatch::Http::UploadedFile)

          # Read the type from the bytes. The file name and the browser's claim can both lie.
          type = Marcel::MimeType.for(file.tempfile)
          item.update!(image: { io: file.tempfile, filename: file.original_filename, content_type: type, identify: false })
          render_item(item)
        end

        def remove_image
          item = @restaurant.pos_items.find(params[:id])
          item.image.purge
          item.touch
          render_item(item)
        end

        def destroy
          item = @restaurant.pos_items.find(params[:id])
          item.destroy!
          render_success(data: { id: item.id, deleted: true })
        end

        private

        def save(item)
          item.transaction do
            item.update!(item_params)
            if params.key?(:recipe)
              item.replace_recipe!(params.permit(recipe: [ :ingredient_id, :quantity, :group, :option ]).fetch(:recipe, []))
            end
          end
        end

        def render_item(item, status: :ok)
          render_success(data: ItemSerializer.new(item.reload, params: { base_url: request.base_url }).serializable_hash, status: status)
        end

        def item_params
          params.permit(
            :name, :price, :is_available, :pos_category_id, translations: PosItem::LANGUAGES,
            modifier_groups: [ :name, :min, :max, { options: [ :name, :price ] } ]
          )
        end
      end
    end
  end
end
