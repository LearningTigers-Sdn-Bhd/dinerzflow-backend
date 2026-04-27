# frozen_string_literal: true

module Api
  module V2
    module ApiKeys
      class ApiKeysController < Api::V2::BaseController
        def index
          api_keys = current_user.api_keys.order(created_at: :desc)
          render_success(data: Api::V2::ApiKeys::ApiKeySerializer.new(api_keys).serializable_hash)
        end

        def create
          api_key = current_user.api_keys.new(api_key_params)

          if api_key.save
            render_success(
              data: Api::V2::ApiKeys::ApiKeySerializer.new(api_key).serializable_hash,
              status: :created
            )
          else
            render_error(errors: api_key.errors)
          end
        end

        def reveal
          api_key = current_user.api_keys.find(params[:id])

          if current_user.valid_password?(params[:password])
            render_success(data: { token: api_key.token_encrypted })
          else
            render_error(message: "Invalid password", status: :unauthorized)
          end
        end

        def destroy
          api_key = current_user.api_keys.find(params[:id])
          api_key.destroy
          render_success(data: { id: params[:id], purged: true })
        end

        private

        def api_key_params
          p = params.key?(:api_key) ? params.require(:api_key) : params
          p.permit(:name, :expired_at)
        end
      end
    end
  end
end
