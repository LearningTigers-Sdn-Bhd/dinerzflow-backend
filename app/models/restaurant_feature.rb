# frozen_string_literal: true

class RestaurantFeature < ApplicationRecord
  belongs_to :restaurant

  # Rows of a feature that was removed from the list below have no name, and the website cannot read those.
  scope :enabled, -> { where(is_enabled: true, feature: features.values) }
  scope :disabled, -> { where(is_enabled: false) }

  enum :feature, {
    table_reservation: 0,
    surprise_mechanics: 1,
    pos_system_integration: 3,
    native_pos: 4
  }

  validates :feature, presence: true, uniqueness: { scope: :restaurant_id }
  validate :config_must_be_valid

  def feature_config
    return nil if feature.blank?

    @feature_config ||= case feature.to_sym
    when :table_reservation
                          Features::TableReservationConfig.new(config)
    when :native_pos
                          Features::NativePosConfig.new(config)
    else
                          # Fallback for features without a specialized class
                          # We can return a simple OpenStruct or the raw config
                          OpenStruct.new(config || {})
    end
  end

  def enabled?
    is_enabled
  end

  private

  def config_must_be_valid
    return if feature_config.nil? || !feature_config.respond_to?(:valid?)
    return if feature_config.valid?

    feature_config.errors.each do |error|
      errors.add(error.attribute, error.message)
    end
  end
end
