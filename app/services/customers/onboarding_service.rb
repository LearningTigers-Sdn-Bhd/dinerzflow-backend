# frozen_string_literal: true

module Customers
  class OnboardingService
    REVIEW_SUBMITTED_POINTS = 50
    FIRST_REVIEW_POINTS = 150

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

    def register_customer(phone:, name: nil, email: nil, age: nil, gender: nil, birth_date: nil, labels: nil)
      customer = find_or_create_customer(
        phone: phone,
        name: name,
        email: email,
        age: age,
        gender: gender,
        birth_date: birth_date
      )
      apply_customer_labels(customer, labels)
      customer = @restaurant.customers.includes(:customer_review, customer_labels: :custom_label).find(customer.id)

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
          birth_date: customer.birth_date,
          is_completed_review: customer.customer_review.present?,
          customer_review: customer_review_payload(customer),
          labels: customer.customer_labels.map { |customer_label| customer_label_payload(customer_label) }
        }
      }
    rescue StandardError => e
      { success: false, message: e.message }
    end

    def update_customer_review(customer_public_id:, message: nil, proof_img_url: nil, star: nil)
      customer = @restaurant.customers.find_by(public_id: customer_public_id)

      return { success: false, message: "Customer not found." } unless customer

      review_message = normalize_review_message(message)
      review_proof_img_url = normalize_review_proof_img_url(proof_img_url)
      review_star = normalize_review_star(star)
      if !star.nil? && review_star.nil? && star.to_s.strip.present?
        return { success: false, message: "star must be an integer between 1 and 5" }
      end

      first_review = customer.customer_reviews.none?

      review = customer.customer_reviews.create!(
        message: review_message,
        proof_img_url: review_proof_img_url,
        star: review_star,
        completed_at: Time.current
      )

      award_review_points(customer: customer, review: review, first_review: first_review)

      {
        success: true,
        message: "Customer review saved.",
        customer: {
          public_id: customer.public_id,
          is_completed_review: customer.customer_review.present?,
          customer_review: customer_review_payload(customer)
        }
      }
    rescue StandardError => e
      { success: false, message: e.message }
    end

    def find_or_create_customer(phone:, name: nil, email: nil, age: nil, gender: nil, birth_date: nil)
      customer = @restaurant.customers.find_by(phone: phone)

      # Normalize gender if provided
      gender = gender.to_s.downcase if gender.present?

      if customer
        # Update optional fields if they are provided and currently blank
        customer.update(name: name) if name.present? && (customer.name == "New Guest" || customer.name.blank?)
        customer.update(email: email) if email.present? && customer.email.blank?
        customer.update(age: age) if age.present? && customer.age.blank?
        customer.update(gender: gender) if gender.present? && customer.gender.blank?
        customer.update(birth_date: birth_date) if birth_date.present? && customer.birth_date.blank?
        return customer
      end

      # Create new customer if not found. Name is required by DB, so fallback to "New Guest"
      @restaurant.customers.create!(
        phone: phone,
        name: name.presence || "New Guest",
        email: email,
        age: age,
        gender: gender,
        birth_date: birth_date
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

    def customer_label_payload(customer_label)
      {
        id: customer_label.id,
        custom_label_id: customer_label.custom_label_id,
        label: customer_label.custom_label.label,
        payload: customer_label.custom_label.payload,
        value: customer_label.value
      }
    end

    def apply_customer_labels(customer, labels)
      normalized_labels = normalize_labels(labels)
      return if normalized_labels.empty?

      labels_by_payload = @restaurant.custom_labels.index_by(&:payload)

      normalized_labels.each do |payload, value|
        custom_label = labels_by_payload[payload]
        next unless custom_label

        customer_label = customer.customer_labels.find_by(custom_label: custom_label)

        if value.nil? || value == ""
          customer_label&.destroy!
          next
        end

        customer_label ||= customer.customer_labels.find_or_initialize_by(custom_label: custom_label)
        customer_label.value = value
        customer_label.save!
      end
    end

    def normalize_labels(labels)
      case labels
      when ActionController::Parameters
        labels.to_unsafe_h.transform_keys(&:to_s)
      when Hash
        labels.transform_keys(&:to_s)
      else
        {}
      end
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

    def award_review_points(customer:, review:, first_review:)
      loyalty_service = Customers::LoyaltyPointsService.new(customer: customer)

      loyalty_service.earn_points_once(
        points: REVIEW_SUBMITTED_POINTS,
        event: "review_submitted",
        source: review,
        note: "Review submitted",
        metadata: {
          "review_id" => review.id,
          "restaurant_id" => @restaurant.id
        }
      )

      return unless first_review

      loyalty_service.earn_points_once_ever(
        points: FIRST_REVIEW_POINTS,
        event: "first_review",
        note: "First review bonus",
        metadata: {
          "review_id" => review.id,
          "restaurant_id" => @restaurant.id
        }
      )
    end
  end
end
