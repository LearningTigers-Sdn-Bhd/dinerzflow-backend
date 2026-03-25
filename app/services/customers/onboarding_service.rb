# frozen_string_literal: true

module Customers
  class OnboardingService
    def initialize(restaurant_id:)
      @restaurant = find_restaurant(restaurant_id)
    end

    def validate_customer(phone:)
      customer = @restaurant.customers.find_by(phone: phone)
      message = customer.present? ? "Customer found." : "Customer not found."
      { exists: customer.present?, customer: customer, success: true, message: message }
    end

    def register_customer(phone:, name: nil, email: nil)
      customer = find_or_create_customer(phone: phone, name: name, email: email)
      { 
        success: true, 
        message: "Customer registered or found successfully.",
        customer: {
          public_id: customer.public_id,
          name: customer.name,
          phone: customer.phone,
          email: customer.email
        }
      }
    rescue StandardError => e
      { success: false, message: e.message }
    end

    def find_or_create_customer(phone:, name: nil, email: nil)
      customer = @restaurant.customers.find_by(phone: phone)
      return customer if customer

      # Create new customer if not found. Name is required by DB, so fallback to "New Guest"
      @restaurant.customers.create!(
        phone: phone,
        name: name.presence || "New Guest",
        email: email
      )
    end

    private

    def find_restaurant(id)
      Restaurant.find_by(public_id: id) ||
        Restaurant.find_by(slug: id) ||
        Restaurant.find_by(id: id) ||
        raise(ActiveRecord::RecordNotFound, "Restaurant not found with id: #{id}")
    end
  end
end
