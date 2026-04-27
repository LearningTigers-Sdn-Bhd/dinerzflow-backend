# frozen_string_literal: true

class WebhookIntegration < ApplicationRecord
  belongs_to :restaurant

  enum :feature, { customer: 0, voucher: 1, table_reservation: 2 }

  validates :webhook_url, presence: true, format: { with: URI::DEFAULT_PARSER.make_regexp(%w[http https]) }
  validates :feature, presence: true, uniqueness: { scope: :restaurant_id }
end
