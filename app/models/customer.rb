# frozen_string_literal: true

class Customer < ApplicationRecord
  include Discardable

  belongs_to :restaurant
  has_many :reservations, dependent: :destroy
  has_many :customer_labels, dependent: :destroy
  has_many :customer_logs, dependent: :destroy
  has_many :custom_labels, through: :customer_labels
  has_many :customer_vouchers, dependent: :destroy
  has_many :vouchers, through: :customer_vouchers
  has_many :voucher_batch_customers, dependent: :destroy
  has_many :customer_reviews, dependent: :destroy
  has_one :customer_review, -> { order(completed_at: :desc, created_at: :desc, id: :desc) }, class_name: "CustomerReview"

  accepts_nested_attributes_for :customer_labels, allow_destroy: true

  validates :public_id, presence: true, uniqueness: true, on: :update
  validates :name, presence: true
  validates :email, uniqueness: { scope: :restaurant_id }, allow_blank: true
  validates :age, numericality: { only_integer: true, greater_than: 0 }, allow_nil: true
  validates :gender, inclusion: { in: %w[male female other] }, allow_blank: true
end
