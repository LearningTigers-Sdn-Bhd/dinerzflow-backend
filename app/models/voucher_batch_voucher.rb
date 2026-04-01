# frozen_string_literal: true

class VoucherBatchVoucher < ApplicationRecord
  belongs_to :voucher_batch
  belongs_to :voucher
end
