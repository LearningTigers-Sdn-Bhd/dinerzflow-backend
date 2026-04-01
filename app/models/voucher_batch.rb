# frozen_string_literal: true

class VoucherBatch < ApplicationRecord
  belongs_to :restaurant

  validates :public_id, presence: true, uniqueness: true
  validates :scope, inclusion: { in: %w[all selective] }
  validates :voucher_ids, presence: true

  before_validation :generate_public_id, on: :create

  private

  def generate_public_id
    self.public_id ||= "BCH_#{SecureRandom.alphanumeric(8).upcase}"
  end
end
