# frozen_string_literal: true

module Vouchers
  class RedemptionService
    def initialize(restaurant_id: nil, authorized_restaurant_ids: nil)
      @restaurant = restaurant_id.present? ? find_restaurant(restaurant_id) : nil
      @authorized_restaurant_ids = authorized_restaurant_ids
    end

    def verify(identifier:)
      cv = find_customer_voucher(identifier)

      return { success: false, message: "Voucher not found." } unless cv
      return { success: false, message: "Voucher is expired or inactive." } unless cv.voucher.active_status && cv.voucher.kept?

      if cv.can_redeem?
        {
          success: true,
          data: {
            public_id: cv.public_id,
            code: cv.code,
            customer: {
              name: cv.customer.name,
              email: cv.customer.email,
              phone: cv.customer.phone
            },
            voucher: {
              name: cv.voucher.name,
              code: cv.voucher.code,
              voucher_type: cv.voucher.voucher_type,
              value: cv.voucher.value,
              description: cv.voucher.description
            },
            restaurant: {
              public_id: cv.voucher.restaurant.public_id,
              name: cv.voucher.restaurant.name,
              slug: cv.voucher.restaurant.slug
            },
            available_redemptions: cv.available_redemptions
          }
        }
      else
        { success: false, message: "Maximum redemptions reached." }
      end
    end

    def redeem(identifier:, redeemer_id: nil, original_amount: nil, final_amount: nil, discounted_amount: nil)
      cv = find_customer_voucher(identifier)
      return { success: false, message: "Voucher not found." } unless cv
      return { success: false, message: "Voucher is expired or inactive." } unless cv.voucher.active_status && cv.voucher.kept?

      if cv.can_redeem?
        redemption = cv.redemptions.new(
          redeemer_id: redeemer_id,
          original_transaction_amount: original_amount,
          final_transaction_amount: final_amount,
          discounted_transaction_amount: discounted_amount
        )

        if redemption.save
          points = redemption.final_transaction_amount.to_i
          Customers::LoyaltyPointsService.new(customer: cv.customer).earn_points_once(
            points: points,
            event: "voucher_redeemed",
            source: redemption,
            note: "Voucher redeemed",
            metadata: {
              "customer_voucher_id" => cv.id,
              "voucher_id" => cv.voucher_id,
              "redemption_id" => redemption.id
            }
          )

          { success: true, message: "Redemption successful. Remaining: #{cv.available_redemptions}" }
        else
          { success: false, message: redemption.errors.full_messages.to_sentence }
        end
      else
        { success: false, message: "Maximum redemptions reached." }
      end
    end

    private

    def find_customer_voucher(identifier)
      # Sanitize identifier (strip hyphens and spaces, upcase)
      sanitized = identifier.to_s.gsub(/[-\s]/, "").upcase

      # Attempt lookup by public_id (UUID) only if it looks like a UUID
      # UUID pattern: 8-4-4-4-12 hex chars
      is_uuid = identifier.to_s.match?(/\A[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}\z/i)

      scope = CustomerVoucher.joins(voucher: :restaurant)
      scope = scope.where(vouchers: { restaurant_id: @restaurant.id }) if @restaurant
      if @authorized_restaurant_ids.present?
        scope = scope.where(vouchers: { restaurant_id: @authorized_restaurant_ids })
      end

      cv = is_uuid ? scope.find_by(public_id: identifier) : nil
      cv ||= scope.find_by(code: sanitized)
      cv
    end

    def find_restaurant(id)
      Restaurant.find_by(public_id: id) ||
        Restaurant.find_by(slug: id) ||
        Restaurant.find_by(id: id) ||
        raise(ActiveRecord::RecordNotFound, "Restaurant not found with id: #{id}")
    end
  end
end
