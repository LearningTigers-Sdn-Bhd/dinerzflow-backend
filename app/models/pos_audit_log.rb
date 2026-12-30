# frozen_string_literal: true

# Who changed what a customer has to pay. Rows are only ever added.
class PosAuditLog < ApplicationRecord
  belongs_to :restaurant
  belongs_to :pos_order
  belongs_to :user

  enum :action, {
    void_item: 0, void_order: 1, discount: 2, voucher: 3, remove_discount: 4, refund: 5, open_item: 6, merge: 7,
    final_discount: 8, offline_price: 9, resolve_payment: 10
  }, prefix: true

  # Staff settled gateway money by hand, so the reason and the reference are all there is to check it with.
  def self.resolve!(money, user:, reason:, detail:)
    raise Pos::Error, "Write down how you solved it, with the Curlec reference." if reason.blank?

    create!(restaurant: money.restaurant, pos_order: money.pos_order, user: user, action: :resolve_payment,
            detail: detail, amount: money.amount, reason: reason)
  end

  def readonly?
    persisted?
  end
end
