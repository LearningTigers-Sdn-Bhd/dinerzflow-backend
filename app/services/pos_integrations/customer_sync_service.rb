# frozen_string_literal: true

module PosIntegrations
  class CustomerSyncService
    def initialize(restaurant, brand)
      @restaurant = restaurant
      @brand = brand
    end

    def sync(ext_customer)
      external_id = ext_customer["id"]
      email = ext_customer["email"]
      phone = ext_customer["phone_number"]

      # 1. Try to find by synced ID
      synced_id_record = CustomerSyncedId.find_by(brand_name: @brand, external_id: external_id)

      if synced_id_record
        update_existing_customer(synced_id_record.customer, ext_customer)
        return synced_id_record.customer
      end

      # 2. Try to find by email or phone within restaurant scope
      customer = find_customer_by_identity(email, phone)

      if customer
        # Link existing customer
        CustomerSyncedId.create!(
          customer: customer,
          brand_name: @brand,
          external_id: external_id,
          metadata: ext_customer.except("id", "email", "phone_number")
        )
        update_existing_customer(customer, ext_customer)
        customer
      else
        # 3. Create new customer
        create_new_customer(ext_customer)
      end
    end

    private

    def find_customer_by_identity(email, phone)
      customer = @restaurant.customers.find_by(email: email.to_s.downcase.strip) if email.present?
      return customer if customer

      if phone.present?
        # Normalize phone: strip everything except digits and take the last 9-10 digits 
        # to match regardless of country code or leading zeros.
        normalized_phone = phone.gsub(/\D/, "").last(10)
        @restaurant.customers.where("phone LIKE ?", "%#{normalized_phone}").first
      end
    end

    def update_existing_customer(customer, ext_data)
      # Update missing or changed fields
      updates = {}
      updates[:name] = ext_data["name"] if ext_data["name"].present? && customer.name.blank?
      updates[:email] = ext_data["email"] if ext_data["email"].present? && customer.email.blank?
      updates[:phone] = ext_data["phone_number"] if ext_data["phone_number"].present? && customer.phone.blank?

      # If we want to always sync the name from POS to DinerzFlow:
      updates[:name] = ext_data["name"] if ext_data["name"].present?

      customer.update(updates) if updates.any?
    end

    def create_new_customer(ext_data)
      Customer.transaction do
        customer = @restaurant.customers.create!(
          name: ext_data["name"] || "POS Customer #{ext_data["id"][0..7]}",
          email: ext_data["email"],
          phone: ext_data["phone_number"]
        )

        CustomerSyncedId.create!(
          customer: customer,
          brand_name: @brand,
          external_id: ext_data["id"],
          metadata: ext_data.except("id", "email", "phone_number")
        )
        customer
      end
    end
  end
end
