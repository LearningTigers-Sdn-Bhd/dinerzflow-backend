# frozen_string_literal: true

class VoucherBatch < ApplicationRecord
  belongs_to :restaurant

  has_many :voucher_batch_vouchers, dependent: :destroy
  has_many :vouchers, through: :voucher_batch_vouchers

  has_many :voucher_batch_customers, dependent: :destroy
  has_many :customers, through: :voucher_batch_customers

  validates :public_id, presence: true, uniqueness: true
  validates :scope, inclusion: { in: %w[all selective] }

  before_validation :generate_public_id, on: :create

  private

  def generate_public_id
    self.public_id ||= "BCH_#{SecureRandom.alphanumeric(8).upcase}"
  end
end
