# frozen_string_literal: true

class VoucherBatchCustomer < ApplicationRecord
  belongs_to :voucher_batch
  belongs_to :customer
end
