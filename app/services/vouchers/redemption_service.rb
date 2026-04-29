# frozen_string_literal: true

module Vouchers
  class RedemptionService
    def initialize(restaurant_id: nil, authorized_restaurant_ids: nil)
      @restaurant = restaurant_id.present? ? find_restaurant(restaurant_id) : nil
      @authorized_restaurant_ids = authorized_restaurant_ids
    end

    def finalize_redemption(cv, amounts, loyverse_receipt_id: nil)
      return { success: false, message: "Voucher not in pending POS state." } unless cv.lifecycle_state == CustomerVoucher::PENDING_POS_STATE

      redemption = cv.redemptions.new(
        original_transaction_amount: amounts[:original_amount],
        final_transaction_amount: amounts[:final_amount],
        discounted_transaction_amount: amounts[:discounted_amount]
      )

      if redemption.save
        remaining_redemptions = cv.voucher.max_redemption - cv.redemptions.count
        finalized_at = Time.current
        cv.update_columns(
          lifecycle_state: remaining_redemptions.zero? ? CustomerVoucher::REDEEMED_STATE : CustomerVoucher::ACTIVE_STATE,
          pos_metadata: (cv.pos_metadata || {}).merge(
            "loyverse_receipt_id" => loyverse_receipt_id,
            "finalized_at" => finalized_at,
            "source" => "pos_webhook"
          ),
          updated_at: finalized_at
        )

        points = redemption.final_transaction_amount.to_i
        Customers::LoyaltyPointsService.new(customer: cv.customer).earn_points_once(
          points: points,
          event: "voucher_redeemed",
          source: redemption,
          note: "Voucher redeemed via POS",
          metadata: {
            "customer_voucher_id" => cv.id,
            "voucher_id" => cv.voucher_id,
            "redemption_id" => redemption.id
          }
        )

        { success: true, redemption: redemption }
      else
        { success: false, message: redemption.errors.full_messages.to_sentence }
      end
    end

    def verify(identifier:)
      cv = find_customer_voucher(identifier)

      return { success: false, message: "Voucher not found." } unless cv
      return { success: false, message: "Voucher is expired or inactive." } unless cv.voucher.active? && cv.voucher.kept?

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

    def redeem(identifier:, redeemer_id: nil, original_amount: nil, final_amount: nil, discounted_amount: nil, pos_sync: false)
      cv = find_customer_voucher(identifier)
      return { success: false, message: "Voucher not found." } unless cv
      return { success: false, message: "Voucher is expired or inactive." } unless cv.voucher.active? && cv.voucher.kept?

      if cv.can_redeem?
        # POS Integration Branching
        if pos_sync && voucher_webhook_redemption_enabled?(cv.voucher.restaurant)
          return prepare_pos_redemption(cv)
        end

        redemption = cv.redemptions.new(
          redeemer_id: redeemer_id,
          original_transaction_amount: original_amount,
          final_transaction_amount: final_amount,
          discounted_transaction_amount: discounted_amount
        )

        if redemption.save
          cv.redeemed! if cv.available_redemptions == 0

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

    def pos_redemption_status(identifier:)
      cv = find_customer_voucher(identifier)
      return { success: false, message: "Voucher not found." } unless cv

      latest_redemption = cv.redemptions.order(redeemed_at: :desc, created_at: :desc).first
      prepared_at = cv.pos_metadata["prepared_at"]
      finalized_at = cv.pos_metadata["finalized_at"]

      finalized_redemption = if latest_redemption && finalized_after_prepare?(latest_redemption, prepared_at, finalized_at)
        latest_redemption
      end

      {
        success: true,
        data: {
          pending: cv.lifecycle_state == CustomerVoucher::PENDING_POS_STATE,
          finalized: finalized_redemption.present?,
          lifecycle_state: cv.lifecycle_state,
          redemption: finalized_redemption,
          pos_metadata: cv.pos_metadata.slice("prepared_at", "finalized_at", "loyverse_receipt_id", "source")
        }
      }
    end

    private

    def voucher_webhook_redemption_enabled?(restaurant)
      ::PosIntegrations::FeatureGate.voucher_webhook_redemption_enabled?(restaurant)
    end

    def prepare_pos_redemption(cv)
      feature = cv.voucher.restaurant.restaurant_features.find_by(feature: "pos_system_integration")
      main_service = ::PosIntegrations::MainService.new(feature)

      # Self-healing: if the voucher is already stuck in pending_pos, clean up the old discount first
      if cv.lifecycle_state == CustomerVoucher::PENDING_POS_STATE && cv.pos_metadata["loyverse_discount_id"].present?
        begin
          main_service.cleanup_voucher_discount(cv.pos_metadata["loyverse_discount_id"])
        rescue StandardError => e
          Rails.logger.warn "Auto-cleanup of old discount failed: #{e.message}"
        end
      end

      begin
        response = main_service.prepare_voucher_discount(cv)
        loyverse_discount_id = response["id"]

        cv.update!(
          lifecycle_state: CustomerVoucher::PENDING_POS_STATE,
          pos_metadata: (cv.pos_metadata || {}).merge(
            "loyverse_discount_id" => loyverse_discount_id,
            "brand" => feature.config["brand_name"],
            "prepared_at" => Time.current
          )
        )

        {
          success: true,
          message: "Voucher applied to POS. Please complete the sale in Loyverse.",
          data: {
            pending: true,
            discount_name: "#{cv.voucher.name} : #{cv.code}"
          }
        }
      rescue StandardError => e
        Rails.logger.error "Loyverse Discount Creation Failed: #{e.message}"
        { success: false, message: "Failed to connect to POS. Please try manual redemption." }
      end
    end

    def cancel_prepare_pos_redemption(identifier:)
      cv = find_customer_voucher(identifier)
      return { success: false, message: "Voucher not found." } unless cv
      return { success: true, message: "Voucher is not pending POS." } unless cv.lifecycle_state == CustomerVoucher::PENDING_POS_STATE

      feature = cv.voucher.restaurant.restaurant_features.find_by(feature: "pos_system_integration")
      main_service = ::PosIntegrations::MainService.new(feature)

      begin
        if cv.pos_metadata["loyverse_discount_id"].present?
          main_service.cleanup_voucher_discount(cv.pos_metadata["loyverse_discount_id"])
        end

        cv.update!(
          lifecycle_state: CustomerVoucher::ACTIVE_STATE,
          pos_metadata: cv.pos_metadata.except("loyverse_discount_id", "brand", "prepared_at")
        )

        { success: true, message: "POS redemption cancelled." }
      rescue StandardError => e
        Rails.logger.error "Failed to cancel POS redemption: #{e.message}"
        { success: false, message: "Failed to connect to POS to cancel." }
      end
    end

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

    def finalized_after_prepare?(redemption, prepared_at, finalized_at)
      prepared_time = safe_time_parse(prepared_at)
      finalized_time = safe_time_parse(finalized_at)

      return finalized_time.present? if prepared_time.blank?

      comparison_time = finalized_time || redemption.redeemed_at
      comparison_time.present? && comparison_time >= prepared_time
    end

    def safe_time_parse(value)
      return value if value.is_a?(Time) || value.is_a?(ActiveSupport::TimeWithZone)
      return nil if value.blank?

      Time.zone.parse(value.to_s)
    rescue ArgumentError, TypeError
      nil
    end
  end
end
