# frozen_string_literal: true

module Api
  module V2
    class RecommendationSerializer < Api::V2::BaseSerializer
      attributes :name, :media_type, :message, :send_order

      attribute :id do |recommendation|
        recommendation.public_id
      end

      attribute :restaurant_id do |recommendation|
        recommendation.restaurant.public_id
      end

      attribute :image_url do |recommendation|
        if recommendation.image? && recommendation.image.attached?
          # Using path helper if configured or absolute url
          Rails.application.routes.url_helpers.url_for(recommendation.image)
        end
      end

      attribute :document_url do |recommendation|
        if recommendation.pdf? && recommendation.document.attached?
          Rails.application.routes.url_helpers.url_for(recommendation.document)
        end
      end

      timestamp_attributes :created_at, :updated_at
    end
  end
end
