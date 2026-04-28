# frozen_string_literal: true

class Customer < ApplicationRecord
  include Discardable
  include V2::LifecycleManagement
  include V2::PublicIdGenerator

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
  has_many :customer_synced_ids, dependent: :destroy
  has_many :customer_reviews, dependent: :destroy
  has_one :customer_review, -> { order(completed_at: :desc, created_at: :desc, id: :desc) }, class_name: "CustomerReview"

  accepts_nested_attributes_for :customer_labels, allow_destroy: true

  after_create_commit :award_account_created_points

  def active_status
    active?
  end

  def active_status=(value)
    self.lifecycle_state = value ? "active" : "archived"
  end

  validates :public_id, presence: true, uniqueness: true, on: :update
  validates :name, presence: true
  validates :email, uniqueness: { scope: :restaurant_id }, allow_blank: true
  validates :age, numericality: { only_integer: true, greater_than: 0 }, allow_nil: true
  validates :gender, inclusion: { in: %w[male female other] }, allow_blank: true

  private

  def award_account_created_points
    Customers::LoyaltyPointsService.new(customer: self).trigger_action(:account_created)
  end
end
