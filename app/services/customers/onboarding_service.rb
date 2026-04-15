# frozen_string_literal: true

module Customers
  class OnboardingService
    def initialize(restaurant_id:)
      @restaurant = find_restaurant(restaurant_id)
    end

    def validate_customer(phone:)
      customer = @restaurant.customers.find_by(phone: phone)
      review_completed = customer&.customer_review.present? || false
      message = customer.present? ? "Customer found." : "Customer not found."
      {
        exists: customer.present?,
        name: customer&.name,
        customer_public_id: customer&.public_id,
        is_completed_review: review_completed,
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
          is_completed_review: customer.customer_review.present?,
          customer_review: customer_review_payload(customer)
        }
      }
    rescue StandardError => e
      { success: false, message: e.message }
    end

    def update_customer_review(customer_public_id:, is_completed_review: nil, message: nil, proof_img_url: nil, star: nil)
      customer = @restaurant.customers.find_by(public_id: customer_public_id)

      return { success: false, message: "Customer not found." } unless customer

      review_message = normalize_review_message(message)
      review_proof_img_url = normalize_review_proof_img_url(proof_img_url)
      review_star = normalize_review_star(star)
      if !star.nil? && review_star.nil? && star.to_s.strip.present?
        return { success: false, message: "star must be an integer between 1 and 5" }
      end

      review_flag = ActiveModel::Type::Boolean.new.cast(is_completed_review) unless is_completed_review.nil?

      should_create_or_update_review =
        if review_flag.nil? && review_message.blank? && review_proof_img_url.blank? && review_star.nil?
          true
        else
          review_flag || review_message.present? || review_proof_img_url.present? || review_star.present?
        end

      if should_create_or_update_review
        customer_review = customer.customer_review || customer.build_customer_review
        customer_review.message = review_message
        customer_review.proof_img_url = review_proof_img_url
        customer_review.star = review_star
        customer_review.completed_at = Time.current
        customer_review.save!
      else
        customer.customer_review&.destroy!
        customer.association(:customer_review).reset
      end

      {
        success: true,
        message: should_create_or_update_review ? "Customer review saved." : "Customer review deleted.",
        customer: {
          public_id: customer.public_id,
          is_completed_review: customer.customer_review.present?,
          customer_review: customer_review_payload(customer)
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

    def customer_review_payload(customer)
      review = customer.customer_review
      return nil unless review

      {
        message: review.message,
        proof_img_url: review.proof_img_url,
        completed_at: review.completed_at,
        star: review.star
      }
    end

    def normalize_review_star(star)
      return nil if star.nil?

      normalized_star = Integer(star.to_s.strip, exception: false)
      return nil if normalized_star.nil?
      return nil unless normalized_star.between?(1, 5)

      normalized_star
    end

    def normalize_review_message(message)
      message.to_s.strip.presence
    end

    def normalize_review_proof_img_url(proof_img_url)
      normalized_proof_img_url = proof_img_url.to_s.strip
      return nil if normalized_proof_img_url.blank?
      return nil if normalized_proof_img_url.casecmp("empty").zero?

      normalized_proof_img_url
    end

    def find_restaurant(id)
      Restaurant.find_by(public_id: id) ||
        Restaurant.find_by(slug: id) ||
        Restaurant.find_by(id: id) ||
        raise(ActiveRecord::RecordNotFound, "Restaurant not found with id: #{id}")
    end
  end
end
