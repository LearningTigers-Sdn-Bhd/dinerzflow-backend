# frozen_string_literal: true

module Vouchers
  class DistributionService
    def initialize(restaurant_id:)
      @restaurant = find_restaurant(restaurant_id)
      @onboarding_service = Customers::OnboardingService.new(restaurant_id: restaurant_id)
    end

    def distribute_to_customer(phone:, name: nil, email: nil, voucher_code: nil, voucher_id: nil)
      vouchers = resolve_vouchers(codes: [ voucher_code ], ids: [ voucher_id ])
      voucher = vouchers.first

      unless voucher
        id_info = voucher_id ? "ID: #{voucher_id}" : "Code: #{voucher_code}"
        return { success: false, message: "Voucher not found or inactive (#{id_info})." }
      end

      customer = find_or_create_customer(phone: phone, name: name, email: email)

      # Check count_limit before creating a new CustomerVoucher
      if voucher.is_limited?
        already_distributed = CustomerVoucher.where(voucher_id: voucher.id).count
        if already_distributed >= voucher.count_limit
          return {
            success: false,
            message: "Voucher \"#{voucher.name}\" has reached its distribution limit of #{voucher.count_limit}."
          }
        end
      end

      # Returns existing if found, or creates new one.
      cv = CustomerVoucher.find_or_create_by(customer: customer, voucher: voucher)

      if cv.persisted?
        { success: true, public_id: cv.public_id, message: "Voucher successfully distributed to #{customer.phone}." }
      else
        { success: false, message: cv.errors.full_messages.to_sentence }
      end
    end

    def bulk_distribute_to_customer(phone:, name: nil, email: nil, voucher_codes: [], voucher_ids: [])
      vouchers = resolve_vouchers(codes: voucher_codes, ids: voucher_ids)

      if vouchers.empty?
        return { success: false, message: "No valid active vouchers found for distribution." }
      end

      customer = find_or_create_customer(phone: phone, name: name, email: email)

      perform_bulk_distribution(vouchers, customer_ids: [ customer.id ])

      # Fetch the customer vouchers for ONLY the vouchers requested in this call
      # and filter for those that are still redeemable.
      # This ensures we don't return unrelated vouchers or those already fully used.
      redeemable_vouchers = CustomerVoucher.where(customer: customer, voucher: vouchers)
                                           .select(&:can_redeem?)

      public_ids = redeemable_vouchers.map(&:public_id)

      {
        success: true,
        message: "#{public_ids.count} vouchers distributed to #{customer.phone}.",
        public_ids: public_ids,
        customer_phone: customer.phone
      }
    end

    def bulk_distribute_to_all_customers(voucher_codes: [], voucher_ids: [])
      vouchers = resolve_vouchers(codes: voucher_codes, ids: voucher_ids)

      if vouchers.empty?
        return { success: false, message: "No active vouchers found for distribution." }
      end

      perform_bulk_distribution(vouchers) # customer_ids: nil handles "all customers"
    end

    def system_distribution(customer_ids: [], voucher_codes: [], voucher_ids: [])
      vouchers = resolve_vouchers(codes: voucher_codes, ids: voucher_ids)

      # Ensure customer_ids belong to this restaurant
      valid_customer_ids = @restaurant.customers.where(id: customer_ids).pluck(:id)

      if vouchers.empty? || valid_customer_ids.empty?
        return { success: false, message: "No valid vouchers or customers found for distribution." }
      end

      perform_bulk_distribution(vouchers, customer_ids: valid_customer_ids)
    end

    def distribute_all_to_customer(phone:, name: nil, email: nil)
      vouchers = @restaurant.vouchers.active

      if vouchers.empty?
        return { success: false, message: "No active vouchers available for distribution at this restaurant." }
      end

      customer = find_or_create_customer(phone: phone, name: name, email: email)

      # Using insert_all via the helper for consistency
      perform_bulk_distribution(vouchers, customer_ids: [ customer.id ])

      # Return all public_ids for this customer's active vouchers at this restaurant.
      public_ids = CustomerVoucher.where(customer: customer, voucher: vouchers).pluck(:public_id)

      { success: true, public_ids: public_ids, message: "All #{vouchers.count} active vouchers processed for #{customer.phone}." }
    end

    def distribute_to_all_customers(voucher_code:)
      vouchers = resolve_vouchers(codes: [ voucher_code ])
      voucher = vouchers.first

      return { success: false, message: "Voucher not found or inactive." } unless voucher

      result = perform_bulk_distribution([ voucher ])

      {
        success: true,
        message: "Voucher #{voucher.code} distributed to #{result[:distributed_count]} customer(s) (#{result[:skipped_count]} skipped due to limit).",
        inserted_count: result[:distributed_count],
        skipped_count: result[:skipped_count],
        skipped_customers: result[:skipped_customers]
      }
    end

    def distribute_to_selected_customers(voucher_public_ids:, customer_public_ids:)
      vouchers  = @restaurant.vouchers.where(public_id: voucher_public_ids)
      customers = @restaurant.customers.where(public_id: customer_public_ids)

      if vouchers.empty?
        return { success: false, message: "No valid vouchers found for this restaurant." }
      end

      if customers.empty?
        return { success: false, message: "No valid customers found for this restaurant." }
      end

      result = perform_bulk_distribution(vouchers, customer_ids: customers.pluck(:id))
      {
        success: true,
        message: "Distributed #{result[:distributed_count]} assignment(s) across #{vouchers.count} voucher(s) to #{customers.count} customer(s).",
        distributed_count: result[:distributed_count],
        skipped_count: result[:skipped_count],
        skipped_customers: result[:skipped_customers]
      }
    end

    def distribute_all_to_all_customers
      vouchers = @restaurant.vouchers.active

      if vouchers.empty?
        return { success: false, message: "No active vouchers found." }
      end

      result = perform_bulk_distribution(vouchers)

      {
        success: true,
        message: "Distributed #{result[:distributed_count]} assignment(s) across #{vouchers.count} vouchers to #{result[:customer_count]} customers.",
        total_inserted: result[:distributed_count],
        skipped_count: result[:skipped_count],
        skipped_customers: result[:skipped_customers]
      }
    end

    def verify(public_id:)
      cv = CustomerVoucher.joins(:voucher).where(vouchers: { restaurant_id: @restaurant.id }).find_by(public_id: public_id)
      return { success: false, message: "Voucher not found." } unless cv
      return { success: false, message: "Voucher is expired or inactive." } unless cv.voucher.active_status && cv.voucher.kept?

      if cv.can_redeem?
        {
          success: true,
          data: {
            public_id: cv.public_id,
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
            available_redemptions: cv.available_redemptions
          }
        }
      else
        { success: false, message: "Maximum redemptions reached." }
      end
    end

    def redeem(public_id:, redeemer_id: nil, original_amount: nil, final_amount: nil, discounted_amount: nil)
      cv = CustomerVoucher.find_by(public_id: public_id)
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
          { success: true, message: "Redemption successful. Remaining: #{cv.available_redemptions}" }
        else
          { success: false, message: redemption.errors.full_messages.to_sentence }
        end
      else
        { success: false, message: "Maximum redemptions reached." }
      end
    end

    def system_get_customer_distributed_vouchers(phone: nil, id: nil, public_id: nil)
      customer = resolve_customer(phone: phone, id: id, public_id: public_id)

      unless customer
        id_info = public_id ? "Public ID: #{public_id}" : "Phone: #{phone}"
        return { success: false, message: "Customer not found (#{id_info}).", vouchers: [] }
      end

      vouchers = fetch_redeemable_vouchers_for_customer(customer)
      {
        success: true,
        vouchers: vouchers,
        customer: { id: customer.id, public_id: customer.public_id, phone: customer.phone },
        message: "Found #{vouchers.count} redeemable vouchers for this customer."
      }
    end

    def webhook_get_customer_distributed_vouchers(phone: nil, id: nil, public_id: nil)
      customer = resolve_customer(phone: phone, id: id, public_id: public_id)

      unless customer
        id_info = public_id ? "Public ID: #{public_id}" : "Phone: #{phone}"
        return { success: false, message: "Customer not found (#{id_info}).", public_ids: [] }
      end

      vouchers = fetch_redeemable_vouchers_for_customer(customer)
      {
        success: true,
        public_ids: vouchers.map { |v| v[:public_id] },
        message: "Found #{vouchers.count} redeemable vouchers for this customer."
      }
    end

    private

    def resolve_vouchers(codes: [], ids: [])
      vouchers_by_code = @restaurant.vouchers.active.where(code: Array(codes).map(&:presence).compact.map(&:upcase))
      vouchers_by_id = @restaurant.vouchers.active.where(id: Array(ids).map(&:presence).compact)

      (vouchers_by_code + vouchers_by_id).uniq
    end

    def perform_bulk_distribution(vouchers, customer_ids: nil)
      target_customer_ids = customer_ids || @restaurant.customers.pluck(:id)

      if target_customer_ids.empty?
        return { success: true, message: "No customers found for distribution.", distributed_count: 0, skipped_count: 0, skipped_customers: [], customer_count: 0 }
      end

      now = Time.current
      attributes = []

      # Track customers skipped due to count_limit per voucher.
      # skipped_customers is an array of { voucher_name, voucher_code, customers: [...] }
      skipped_per_voucher = []

      vouchers.each do |voucher|
        capacity = remaining_capacity(voucher)

        if capacity == 0
          # All target customers are skipped for this voucher
          skipped_customers_for_voucher = Customer.where(id: target_customer_ids).map do |c|
            { public_id: c.public_id, name: c.name, phone: c.phone, email: c.email }
          end
          skipped_per_voucher << {
            voucher_name: voucher.name,
            voucher_code: voucher.code,
            customers: skipped_customers_for_voucher
          }
          next
        end

        # Determine which customers to actually distribute to vs skip
        if capacity < target_customer_ids.size
          distribute_to_ids = target_customer_ids.first(capacity)
          overflow_ids      = target_customer_ids.drop(capacity)

          skipped_customers_for_voucher = Customer.where(id: overflow_ids).map do |c|
            { public_id: c.public_id, name: c.name, phone: c.phone, email: c.email }
          end
          skipped_per_voucher << {
            voucher_name: voucher.name,
            voucher_code: voucher.code,
            customers: skipped_customers_for_voucher
          }
        else
          distribute_to_ids = target_customer_ids
        end

        distribute_to_ids.each do |customer_id|
          attributes << {
            customer_id: customer_id,
            voucher_id: voucher.id,
            created_at: now,
            updated_at: now,
            distributed_at: now
          }
        end
      end

      total_inserted = 0
      attributes.each_slice(1000) do |batch|
        # insert_all automatically skips records that violate the unique constraint (customer_id, voucher_id)
        result = CustomerVoucher.insert_all(batch, unique_by: [ :customer_id, :voucher_id ])
        total_inserted += result.rows.length
      end

      total_skipped = skipped_per_voucher.sum { |entry| entry[:customers].size }

      {
        success: true,
        message: "Distributed #{total_inserted} assignments, #{total_skipped} skipped due to count limit.",
        distributed_count: total_inserted,
        skipped_count: total_skipped,
        skipped_customers: skipped_per_voucher,
        customer_count: target_customer_ids.count
      }
    end

    # Returns how many more CustomerVoucher rows can be created for this voucher.
    # Returns Float::INFINITY for unlimited vouchers.
    def remaining_capacity(voucher)
      return Float::INFINITY unless voucher.is_limited?
      distributed = CustomerVoucher.where(voucher_id: voucher.id).count
      [ voucher.count_limit - distributed, 0 ].max
    end

    def find_restaurant(id)
      Restaurant.find_by(public_id: id) ||
        Restaurant.find_by(slug: id) ||
        Restaurant.find_by(id: id) ||
        raise(ActiveRecord::RecordNotFound, "Restaurant not found with id: #{id}")
    end

    def find_or_create_customer(phone:, name: nil, email: nil)
      @onboarding_service.find_or_create_customer(phone: phone, name: name, email: email)
    end

    def resolve_customer(phone: nil, id: nil, public_id: nil)
      if id
        @restaurant.customers.find_by(id: id)
      elsif public_id
        @restaurant.customers.find_by(public_id: public_id)
      else
        @restaurant.customers.find_by(phone: phone)
      end
    end

    def fetch_redeemable_vouchers_for_customer(customer)
      customer_vouchers = CustomerVoucher.joins(:voucher)
                              .where(customer: customer)
                              .where(vouchers: { restaurant_id: @restaurant.id, active_status: true, deleted_at: nil })

      redeemable = customer_vouchers.includes(:redemptions, :voucher).select(&:can_redeem?)

      redeemable.map do |cv|
        {
          public_id: cv.public_id,
          distributed_at: cv.distributed_at || cv.created_at,
          available_redemptions: cv.available_redemptions,
          voucher: {
            name: cv.voucher.name,
            code: cv.voucher.code,
            voucher_type: cv.voucher.voucher_type,
            value: cv.voucher.value,
            description: cv.voucher.description,
            valid_until: cv.voucher.valid_until
          }
        }
      end
    end
  end
end
