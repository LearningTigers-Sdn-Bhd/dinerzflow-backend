# frozen_string_literal: true

module Api
  module V1
    class ApiKeysController < Api::V1::BaseController
      def index
        @api_keys = current_user.api_keys.order(created_at: :desc)
        render json: @api_keys.map { |key| format_api_key(key) }
      end

      def create
        @api_key = current_user.api_keys.new(api_key_params)

        if @api_key.save
          render json: format_api_key(@api_key, include_raw: true), status: :created
        else
          render json: { errors: @api_key.errors.full_messages }, status: :unprocessable_content
        end
      end

      def reveal
        @api_key = current_user.api_keys.find(params[:id])

        if current_user.valid_password?(params[:password])
          render json: { token: @api_key.token_encrypted }
        else
          render json: { error: "Invalid password" }, status: :unauthorized
        end
      end

      def destroy
        @api_key = current_user.api_keys.find(params[:id])
        @api_key.destroy
        head :no_content
      end

      private

      def api_key_params
        params.require(:api_key).permit(:name, :expired_at)
      end

      def format_api_key(key, include_raw: false)
        {
          id: key.id,
          name: key.name,
          key_prefix: key.key_prefix,
          expired_at: key.expired_at,
          last_used_at: key.last_used_at,
          created_at: key.created_at,
          token: include_raw ? key.raw_token : nil
        }.compact
      end
    end
  end
end
