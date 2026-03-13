# frozen_string_literal: true

class VoucherDistributionService
  def initialize(restaurant_id:)
    @restaurant = find_restaurant(restaurant_id)
  end

  def distribute_one(phone:, voucher_code:)
    customer = find_or_create_customer(phone: phone)
    voucher = @restaurant.vouchers.active.find_by(code: voucher_code)

    return { success: false, message: "Voucher not found or inactive." } unless voucher

    cv = CustomerVoucher.new(customer: customer, voucher: voucher)
    if cv.save
      { success: true, data: cv, message: "Voucher #{voucher_code} assigned to #{phone}." }
    else
      { success: false, message: cv.errors.full_messages.to_sentence }
    end
  end

  def distribute_all(phone:)
    customer = find_or_create_customer(phone: phone)
    vouchers = @restaurant.vouchers.active

    results = { success: [], skipped: [], failed: [] }

    vouchers.each do |voucher|
      cv = CustomerVoucher.new(customer: customer, voucher: voucher)
      if cv.save
        results[:success] << voucher.code
      elsif cv.errors[:customer_id].include?("has already received this voucher")
        results[:skipped] << voucher.code
      else
        results[:failed] << { code: voucher.code, errors: cv.errors.full_messages }
      end
    end

    message = "#{results[:success].count} vouchers assigned, #{results[:skipped].count} skipped."
    { success: true, results: results, message: message }
  end

  def redeem(public_id:)
    cv = CustomerVoucher.find_by(public_id: public_id)
    return { success: false, message: "Voucher not found." } unless cv
    return { success: false, message: "Voucher is expired or inactive." } unless cv.voucher.active_status && cv.voucher.kept?

    if cv.can_redeem?
      cv.redeem_count += 1
      cv.redeemed_at ||= Time.current
      if cv.save
        { success: true, message: "Redemption successful. Remaining: #{cv.available_redemptions}" }
      else
        { success: false, message: cv.errors.full_messages.to_sentence }
      end
    else
      { success: false, message: "Maximum redemptions reached." }
    end
  end

  private

  def find_restaurant(id)
    Restaurant.find_by(public_id: id) ||
      Restaurant.find_by(slug: id) ||
      Restaurant.find_by(id: id) ||
      raise(ActiveRecord::RecordNotFound, "Restaurant not found with id: #{id}")
  end

  def find_or_create_customer(phone:)
    customer = @restaurant.customers.find_by(phone: phone)
    return customer if customer

    # Create new customer if not found. Name is required by DB, so fallback to "New Guest"
    @restaurant.customers.create!(
      phone: phone,
      name: "New Guest"
    )
  end
end
