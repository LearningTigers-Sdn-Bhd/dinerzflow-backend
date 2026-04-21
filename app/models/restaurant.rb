# frozen_string_literal: true

class Restaurant < ApplicationRecord
  include Discardable
  include Slugify

  has_many :restaurant_users, dependent: :destroy
  has_many :users, through: :restaurant_users
  has_many :restaurant_recommendations, dependent: :destroy
  has_many :vouchers, dependent: :destroy
  has_many :sections, dependent: :destroy
  has_many :customers, dependent: :destroy
  has_many :restaurant_features, dependent: :destroy
  has_many :enabled_restaurant_features, -> { enabled }, class_name: "RestaurantFeature"
  has_many :custom_labels, dependent: :destroy
  has_many :outbound_webhooks, dependent: :destroy
  has_many :voucher_batches, dependent: :destroy
  has_many :customer_spreadsheet_exports, dependent: :destroy

  accepts_nested_attributes_for :custom_labels, allow_destroy: true
  accepts_nested_attributes_for :restaurant_features, allow_destroy: true

  validates :public_id, presence: true, uniqueness: true, on: :update
  validates :name, presence: true
  validates :slug, uniqueness: true
  validates :timezone, presence: true
  validate :timezone_must_be_supported
  validate :custom_labels_payloads_must_be_unique

  slugify :name

  private

  def timezone_must_be_supported
    return if timezone.blank?
    return if ActiveSupport::TimeZone[timezone].present?

    errors.add(:timezone, "is not a valid timezone")
  end

  def custom_labels_payloads_must_be_unique
    active_labels = custom_labels.reject(&:marked_for_destruction?)
    payloads = active_labels.filter_map do |label|
      next if label.label.blank? && label.payload.blank?

      label.payload.presence || label.label.to_s.parameterize
    end

    return if payloads.uniq.size == payloads.size

    errors.add(:custom_labels, "payload has already been taken")
  end
end
