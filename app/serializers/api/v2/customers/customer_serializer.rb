# frozen_string_literal: true

class Api::V2::Customers::CustomerSerializer < Api::V2::BaseSerializer
  attributes :name, :email, :phone, :gender, :age, :lifecycle_state

  attribute :id do |customer|
    customer.public_id
  end

  attribute :restaurant_id do |customer|
    customer.restaurant.public_id
  end

  attribute :birth_date do |customer|
    customer.birth_date&.iso8601
  end

  attribute :current_loyalty_points do |customer|
    customer.customer_loyalty_point&.current_points || 0
  end

  attribute :latest_review do |customer|
    review = customer.customer_review
    next nil unless review

    {
      id: review.id,
      message: review.message,
      proof_img_url: review.proof_img_url,
      completed_at: review.completed_at&.iso8601,
      star: review.star
    }
  end

  attribute :labels do |customer|
    customer.customer_labels.map do |label|
      {
        id: label.id,
        custom_label_id: label.custom_label_id,
        label: label.custom_label.label,
        payload: label.custom_label.payload,
        value: label.value
      }
    end
  end

  attribute :synced_ids do |customer|
    if customer.association(:customer_synced_ids).loaded?
      customer.customer_synced_ids.map do |synced_id|
        {
          brand_name: synced_id.brand_name,
          external_id: synced_id.external_id
        }
      end
    else
      []
    end
  end

  timestamp_attributes :created_at, :updated_at
end
