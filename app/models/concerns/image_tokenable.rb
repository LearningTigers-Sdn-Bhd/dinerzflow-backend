# frozen_string_literal: true

module ImageTokenable
  extend ActiveSupport::Concern

  included do
    attribute :image_token, :string
    after_save :process_image_token, if: -> { image_token.present? || image_token == "" }
  end

  private

  def process_image_token
    if image_token.to_s.empty?
      image&.destroy
    else
      img = image || build_image
      img.update(image_token: image_token)
    end
  end
end
