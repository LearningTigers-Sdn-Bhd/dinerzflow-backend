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
      Rails.logger.debug "PosIntegrations::CustomerSyncService: finding by email=#{email}, phone=#{phone}"
      customer = @restaurant.customers.find_by(email: email) if email.present?
      return customer if customer

      @restaurant.customers.find_by(phone: phone) if phone.present?
    end

    def update_existing_customer(customer, ext_data)
      customer.update(
        name: ext_data["name"] || customer.name,
        email: ext_data["email"] || customer.email,
        phone: ext_data["phone_number"] || customer.phone
      )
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
