# frozen_string_literal: true

class Customer < ApplicationRecord
  include Discardable

  ACCOUNT_CREATED_POINTS = 300

  belongs_to :restaurant
  has_many :reservations, dependent: :destroy
  has_many :customer_labels, dependent: :destroy
  has_many :customer_logs, dependent: :delete_all
  has_one :customer_loyalty_point, dependent: :destroy
  has_many :customer_loyalty_point_transactions, dependent: :destroy
  has_many :custom_labels, through: :customer_labels
  has_many :customer_vouchers, dependent: :destroy
  has_many :vouchers, through: :customer_vouchers
  has_many :voucher_batch_customers, dependent: :destroy
  has_many :customer_reviews, dependent: :destroy
  has_one :customer_review, -> { order(completed_at: :desc, created_at: :desc, id: :desc) }, class_name: "CustomerReview"

  accepts_nested_attributes_for :customer_labels, allow_destroy: true

  after_create_commit :award_account_created_points

  validates :public_id, presence: true, uniqueness: true, on: :update
  validates :name, presence: true
  validates :email, uniqueness: { scope: :restaurant_id }, allow_blank: true
  validates :age, numericality: { only_integer: true, greater_than: 0 }, allow_nil: true
  validates :gender, inclusion: { in: %w[male female other] }, allow_blank: true

  private

  def award_account_created_points
    Customers::LoyaltyPointsService.new(customer: self).earn_points_once_ever(
      points: ACCOUNT_CREATED_POINTS,
      event: "customer_account_created",
      note: "Customer account created",
      metadata: { "restaurant_id" => restaurant_id },
      log: true,
      log_action_name: "received welcome bonus",
      log_action_description: "Received #{ACCOUNT_CREATED_POINTS} loyalty points for new customer signup"
    )
  end
end
