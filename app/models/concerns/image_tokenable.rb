# frozen_string_literal: true

module ImageTokenable
  extend ActiveSupport::Concern

  included do
    attr_accessor :image_token
    after_save :process_image_token, if: -> { !image_token.nil? }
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
