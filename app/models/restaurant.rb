# frozen_string_literal: true

class Restaurant < ApplicationRecord
  include Discardable
  include Slugify

  has_many :restaurant_users, dependent: :destroy
  has_many :users, through: :restaurant_users
  has_many :images, as: :imageable, dependent: :destroy
  has_many :vouchers, dependent: :destroy
  has_many :sections, dependent: :destroy
  has_many :customers, dependent: :destroy
  has_many :restaurant_features, dependent: :destroy
  has_many :custom_labels, dependent: :destroy
  has_many :outbound_webhooks, dependent: :destroy

  accepts_nested_attributes_for :custom_labels, allow_destroy: true
  accepts_nested_attributes_for :restaurant_features, allow_destroy: true

  validates :public_id, presence: true, uniqueness: true, on: :update
  validates :name, presence: true
  validates :slug, uniqueness: true

  slugify :name
end
