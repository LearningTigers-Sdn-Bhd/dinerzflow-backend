# frozen_string_literal: true

module Customers
  class OnboardingService
    def initialize(restaurant_id:)
      @restaurant = find_restaurant(restaurant_id)
    end

    def validate_customer(phone:)
      customer = @restaurant.customers.find_by(phone: phone)
      message = customer.present? ? "Customer found." : "Customer not found."
      {
        exists: customer.present?,
        name: customer&.name,
        customer_public_id: customer&.public_id,
        is_completed_review: customer&.is_completed_review || false,
        customer: customer,
        success: true,
        message: message
      }
    end

    def register_customer(phone:, name: nil, email: nil, age: nil, gender: nil)
      customer = find_or_create_customer(phone: phone, name: name, email: email, age: age, gender: gender)
      {
        success: true,
        message: "Customer registered or found successfully.",
        customer: {
          public_id: customer.public_id,
          name: customer.name,
          phone: customer.phone,
          email: customer.email,
          age: customer.age,
          gender: customer.gender,
          is_completed_review: customer.is_completed_review
        }
      }
    rescue StandardError => e
      { success: false, message: e.message }
    end

    def update_customer_review(customer_public_id:)
      customer = @restaurant.customers.find_by(public_id: customer_public_id)

      return { success: false, message: "Customer not found." } unless customer

      customer.update!(is_completed_review: true)

      {
        success: true,
        message: "Customer review marked as completed.",
        customer: {
          public_id: customer.public_id,
          is_completed_review: customer.is_completed_review
        }
      }
    rescue StandardError => e
      { success: false, message: e.message }
    end

    def find_or_create_customer(phone:, name: nil, email: nil, age: nil, gender: nil)
      customer = @restaurant.customers.find_by(phone: phone)

      # Normalize gender if provided
      gender = gender.to_s.downcase if gender.present?

      if customer
        # Update optional fields if they are provided and currently blank
        customer.update(name: name) if name.present? && (customer.name == "New Guest" || customer.name.blank?)
        customer.update(email: email) if email.present? && customer.email.blank?
        customer.update(age: age) if age.present? && customer.age.blank?
        customer.update(gender: gender) if gender.present? && customer.gender.blank?
        return customer
      end

      # Create new customer if not found. Name is required by DB, so fallback to "New Guest"
      @restaurant.customers.create!(
        phone: phone,
        name: name.presence || "New Guest",
        email: email,
        age: age,
        gender: gender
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
