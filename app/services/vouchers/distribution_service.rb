# frozen_string_literal: true

module Vouchers
  class DistributionService
    def initialize(restaurant_id:)
      @restaurant = find_restaurant(restaurant_id)
      @onboarding_service = Customers::OnboardingService.new(restaurant_id: restaurant_id)
    end

    # Webhook: Distribute a single voucher to a specific customer.
    def distribute_to_customer(phone:, name: nil, email: nil, voucher_code: nil, voucher_id: nil)
      vouchers = resolve_vouchers(codes: [ voucher_code ], ids: [ voucher_id ])
      voucher = vouchers.first

      unless voucher
        id_info = voucher_id ? "ID: #{voucher_id}" : "Code: #{voucher_code}"
        return { success: false, message: "Voucher not found or inactive (#{id_info})." }
      end

      customer = find_or_create_customer(phone: phone, name: name, email: email)

      # Check if already assigned
      cv = CustomerVoucher.find_by(customer: customer, voucher: voucher)
      if cv
        # Trigger warmer job just in case the image was deleted from storage
        ::Vouchers::ImageWarmerJob.perform_later(cv.public_id)

        return {
          success: true,
          customer_vouchers: [ { public_id: cv.public_id, code: cv.code } ],
          message: "Voucher \"#{voucher.name}\" is already assigned to #{customer.phone}.",
          already_assigned: true
        }
      end

      result = perform_bulk_distribution([ voucher ], customer_ids: [ customer.id ])

      if result[:distributed_count].positive?
        cv = CustomerVoucher.find_by(customer: customer, voucher: voucher)
        {
          success: true,
          customer_vouchers: [ { public_id: cv.public_id, code: cv.code } ],
          message: "Voucher successfully distributed to #{customer.phone}."
        }
      elsif result[:skipped_count].positive?
        { success: false, message: "Voucher \"#{voucher.name}\" has reached its distribution limit." }
      else
        { success: false, message: "Distribution failed." }
      end
    end

    # Webhook: Distribute multiple vouchers to a specific customer.
    def bulk_distribute_to_customer(phone:, name: nil, email: nil, voucher_codes: [], voucher_ids: [])
      vouchers = resolve_vouchers(codes: voucher_codes, ids: voucher_ids)

      if vouchers.empty?
        return { success: false, message: "No valid active vouchers found for distribution." }
      end

      customer = find_or_create_customer(phone: phone, name: name, email: email)
      result = perform_bulk_distribution(vouchers, customer_ids: [ customer.id ])

      # Fetch all target vouchers for this customer
      customer_vouchers = CustomerVoucher.where(customer: customer, voucher: vouchers).map { |cv| { public_id: cv.public_id, code: cv.code } }

      {
        success: true,
        message: "#{customer_vouchers.count} vouchers processed for #{customer.phone}.",
        customer_vouchers: customer_vouchers,
        customer_phone: customer.phone,
        distributed_count: result[:distributed_count],
        skipped_count: result[:skipped_count]
      }
    end

    # Webhook: Distribute all active vouchers to a specific customer.
    def distribute_all_to_customer(phone:, name: nil, email: nil)
      vouchers = @restaurant.vouchers.active

      if vouchers.empty?
        return { success: false, message: "No active vouchers available for distribution." }
      end

      customer = find_or_create_customer(phone: phone, name: name, email: email)
      result = perform_bulk_distribution(vouchers, customer_ids: [ customer.id ])

      customer_vouchers = CustomerVoucher.where(customer: customer, voucher: vouchers).map { |cv| { public_id: cv.public_id, code: cv.code } }

      {
        success: true,
        customer_vouchers: customer_vouchers,
        message: "All #{vouchers.count} active vouchers processed for #{customer.phone}.",
        distributed_count: result[:distributed_count],
        skipped_count: result[:skipped_count]
      }
    end

    # System: Distribute a single voucher to all customers of the restaurant.
    def distribute_to_all_customers(voucher_code:)
      vouchers_to_distribute = resolve_vouchers(codes: [ voucher_code ])
      voucher = vouchers_to_distribute.first

      return { success: false, message: "Voucher not found or inactive." } unless voucher

      customers = @restaurant.customers
      result = perform_bulk_distribution([ voucher ], customer_ids: customers.pluck(:id))

      if result[:distributed_count].positive?
        batch = VoucherBatch.create!(
          restaurant: @restaurant,
          scope: "all",
          event_message: "festives"
        )
        batch.vouchers << voucher

        dispatch_send_voucher(
          batch: batch,
          customers: customers
        )
      end

      {
        success: true,
        message: "Voucher #{voucher.code} distributed to #{result[:distributed_count]} customer(s) (#{result[:skipped_count]} skipped due to limit).",
        inserted_count: result[:distributed_count],
        skipped_count: result[:skipped_count],
        skipped_customers: result[:skipped_customers]
      }
    end

    # System: Distribute specific vouchers to a specific list of customers.
    def distribute_to_selected_customers(voucher_public_ids:, customer_public_ids:)
      vouchers_to_distribute = @restaurant.vouchers.active.where(public_id: voucher_public_ids)
      customers = @restaurant.customers.where(public_id: customer_public_ids)

      if vouchers_to_distribute.empty?
        return { success: false, message: "No valid vouchers found." }
      end

      if customers.empty?
        return { success: false, message: "No valid customers found." }
      end

      result = perform_bulk_distribution(vouchers_to_distribute, customer_ids: customers.pluck(:id))

      if result[:distributed_count].positive?
        batch = VoucherBatch.create!(
          restaurant: @restaurant,
          scope: "selective",
          event_message: "festives"
        )
        batch.vouchers << vouchers_to_distribute
        batch.customers << customers

        dispatch_send_voucher(
          batch: batch,
          customers: customers
        )
      end

      {
        success: true,
        message: "Processed #{vouchers_to_distribute.count} voucher(s) for #{customers.count} customer(s).",
        distributed_count: result[:distributed_count],
        skipped_count: result[:skipped_count],
        skipped_customers: result[:skipped_customers]
      }
    end

    # System: Distribute all active vouchers to all customers.
    def distribute_all_to_all_customers
      vouchers_to_distribute = @restaurant.vouchers.active
      customers = @restaurant.customers

      if vouchers_to_distribute.empty?
        return { success: false, message: "No active vouchers found." }
      end

      result = perform_bulk_distribution(vouchers_to_distribute, customer_ids: customers.pluck(:id))

      if result[:distributed_count].positive?
        batch = VoucherBatch.create!(
          restaurant: @restaurant,
          scope: "all",
          event_message: "festives"
        )
        batch.vouchers << vouchers_to_distribute

        dispatch_send_voucher(
          batch: batch,
          customers: customers
        )
      end

      {
        success: true,
        message: "Distributed #{result[:distributed_count]} assignment(s) across #{vouchers_to_distribute.count} vouchers.",
        total_inserted: result[:distributed_count],
        skipped_count: result[:skipped_count],
        skipped_customers: result[:skipped_customers]
      }
    end

    # System & Webhook: Fetch all redeemable vouchers for a customer.
    def get_customer_vouchers(phone: nil, id: nil, public_id: nil, full_details: false)
      customer = resolve_customer(phone: phone, id: id, public_id: public_id)

      unless customer
        id_info = public_id ? "Public ID: #{public_id}" : "Phone: #{phone}"
        return { success: false, message: "Customer not found (#{id_info}).", vouchers: [], customer_vouchers: [] }
      end

      vouchers_data = fetch_redeemable_vouchers_for_customer(customer)

      result = {
        success: true,
        customer: { id: customer.id, public_id: customer.public_id, phone: customer.phone },
        message: "Found #{vouchers_data.count} redeemable vouchers."
      }

      if full_details
        result[:vouchers] = vouchers_data
      else
        result[:customer_vouchers] = vouchers_data.map { |v| { public_id: v[:public_id], code: v[:code] } }
      end

      result
    end

    private

    def dispatch_send_voucher(batch:, customers:)
      webhook = @restaurant.outbound_webhooks.find_by(feature: :voucher)
      return unless webhook&.webhook_url.present?

      receivers = customers.map { |c| { name: c.name, phone: c.phone } }

      Webhooks::DispatchJob.perform_later(
        webhook.webhook_url,
        "send_voucher",
        {
          batch_id: batch.public_id,
          receivers: receivers,
          event_message: batch.event_message
        }
      )
    end

    def resolve_vouchers(codes: [], ids: [])
      vouchers_by_code = @restaurant.vouchers.active.where(code: Array(codes).map(&:presence).compact.map(&:upcase))
      vouchers_by_id = @restaurant.vouchers.active.where(public_id: Array(ids).map(&:presence).compact)

      (vouchers_by_code + vouchers_by_id).uniq
    end

    def perform_bulk_distribution(vouchers, customer_ids: nil)
      target_customer_ids = customer_ids || @restaurant.customers.pluck(:id)
      return empty_distribution_result if target_customer_ids.empty?

      distribution_data = build_distribution_data(vouchers, target_customer_ids)
      inserted_public_ids = execute_batch_insert(distribution_data[:attributes])

      # Warm the cache for all newly created vouchers
      inserted_public_ids.each do |public_id|
        ::Vouchers::ImageWarmerJob.perform_later(public_id)
      end

      {
        success: true,
        distributed_count: inserted_public_ids.count,
        skipped_count: distribution_data[:total_skipped],
        skipped_customers: distribution_data[:skipped_per_voucher],
        customer_count: target_customer_ids.count
      }
    end

    def build_distribution_data(vouchers, target_customer_ids)
      now = Time.current
      attributes = []
      skipped_per_voucher = []
      total_skipped = 0

      vouchers.each do |voucher|
        capacity = remaining_capacity(voucher)

        if capacity <= 0
          skipped = capture_skipped_customers(voucher, target_customer_ids)
          skipped_per_voucher << skipped
          total_skipped += skipped[:customers].size
          next
        end

        if capacity >= target_customer_ids.size
          to_distribute_ids = target_customer_ids
          overflow_ids = []
        else
          to_distribute_ids = target_customer_ids.first(capacity)
          overflow_ids = target_customer_ids.drop(capacity)
        end

        if overflow_ids.any?
          skipped = capture_skipped_customers(voucher, overflow_ids)
          skipped_per_voucher << skipped
          total_skipped += skipped[:customers].size
        end

        to_distribute_ids.each do |customer_id|
          attributes << {
            customer_id: customer_id,
            voucher_id: voucher.id,
            code: generate_unique_code,
            created_at: now,
            updated_at: now,
            distributed_at: now
          }
        end
      end

      { attributes: attributes, skipped_per_voucher: skipped_per_voucher, total_skipped: total_skipped }
    end

    def generate_unique_code
      loop do
        # Generate 8 characters alphanumeric code
        code = SecureRandom.alphanumeric(8).upcase
        break code unless CustomerVoucher.exists?(code: code)
      end
    end

    def execute_batch_insert(attributes)
      public_ids = []
      attributes.each_slice(1000) do |batch|
        result = CustomerVoucher.insert_all(batch, returning: [ :public_id ], unique_by: [ :customer_id, :voucher_id ])
        public_ids += result.rows.flatten
      end
      public_ids
    end

    def capture_skipped_customers(voucher, customer_ids)
      {
        voucher_name: voucher.name,
        voucher_code: voucher.code,
        customers: Customer.where(id: customer_ids).map { |c| { public_id: c.public_id, name: c.name, phone: c.phone, email: c.email } }
      }
    end

    def empty_distribution_result
      { success: true, message: "No customers found.", distributed_count: 0, skipped_count: 0, skipped_customers: [], customer_count: 0 }
    end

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
          code: cv.code,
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
