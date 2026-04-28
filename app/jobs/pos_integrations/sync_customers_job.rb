# frozen_string_literal: true

module PosIntegrations
  class SyncCustomersJob < ApplicationJob
    queue_as :default

    def perform(restaurant_id, cursor = nil)
      restaurant = Restaurant.find(restaurant_id)
      feature = restaurant.restaurant_features.find_by(feature: :pos_system_integration)

      return if feature.blank? || !feature.is_enabled

      service = PosIntegrations::MainService.new(feature)
      brand = feature.config["brand_name"]
      
      response = service.pull_customers(cursor: cursor)
      customers = response["customers"] || []
      
      customers.each do |ext_customer|
        sync_customer(restaurant, brand, ext_customer)
      end

      # Handle pagination
      next_cursor = response["cursor"]
      SyncCustomersJob.perform_later(restaurant_id, next_cursor) if next_cursor.present?
    end

    private

    def sync_customer(restaurant, brand, ext_customer)
      external_id = ext_customer["id"]
      email = ext_customer["email"]
      phone = ext_customer["phone_number"]

      # 1. Try to find by synced ID
      synced_id_record = CustomerSyncedId.find_by(brand_name: brand, external_id: external_id)
      
      if synced_id_record
        update_existing_customer(synced_id_record.customer, ext_customer)
        return
      end

      # 2. Try to find by email or phone within restaurant scope
      customer = find_customer_by_identity(restaurant, email, phone)

      if customer
        # Link existing customer
        CustomerSyncedId.create!(
          customer: customer,
          brand_name: brand,
          external_id: external_id,
          metadata: ext_customer.except("id", "email", "phone_number")
        )
        update_existing_customer(customer, ext_customer)
      else
        # 3. Create new customer
        create_new_customer(restaurant, brand, ext_customer)
      end
    end

    def find_customer_by_identity(restaurant, email, phone)
      return restaurant.customers.find_by(email: email) if email.present?
      return restaurant.customers.find_by(phone: phone) if phone.present?
      nil
    end

    def update_existing_customer(customer, ext_data)
      customer.update(
        name: ext_data["name"] || customer.name,
        email: ext_data["email"] || customer.email,
        phone: ext_data["phone_number"] || customer.phone
      )
    end

    def create_new_customer(restaurant, brand, ext_data)
      Customer.transaction do
        customer = restaurant.customers.create!(
          name: ext_data["name"] || "POS Customer #{ext_data["id"][0..7]}",
          email: ext_data["email"],
          phone: ext_data["phone_number"]
        )

        CustomerSyncedId.create!(
          customer: customer,
          brand_name: brand,
          external_id: ext_data["id"],
          metadata: ext_data.except("id", "email", "phone_number")
        )
      end
    end
  end
end
