# frozen_string_literal: true

module Webhooks
  module Definitions
    class Onboarding
      ENDPOINTS = [
        {
          slug: "onboarding-validate-customer",
          name: "Validate Customer",
          description: "Checks if a customer exists in the system based on their phone number.",
          category: "onboarding",
          selection_mode: "none",
          method: "POST",
          path: "/api/v1/webhooks/onboarding/validate_customer",
          payload_example: {
            restaurant_public_id: "string",
            phone: "string"
          },
          response_scenarios: [
            {
              label: "Success (Customer Found)",
              body: {
                exists: true,
                name: "John Doe",
                customer_public_id: "cust_123",
                is_completed_review: true,
                success: true,
                message: "Customer found"
              }
            },
            {
              label: "Success (Not Found)",
              body: {
                exists: false,
                name: nil,
                customer_public_id: nil,
                is_completed_review: false,
                success: true,
                message: "Customer not found"
              }
            },
            {
              label: "Unauthorized",
              body: { error: "Invalid or expired API key" }
            },
            {
              label: "Forbidden",
              body: { message: "You do not have access to this restaurant", success: false }
            }
          ]
        },
        {
          slug: "onboarding-register",
          name: "Register Customer",
          description: "Creates a new customer record (or returns the existing one).",
          category: "onboarding",
          selection_mode: "multi",
          context_key: :custom_labels,
          method: "POST",
          path: "/api/v1/webhooks/onboarding/register",
          payload_example: {
            restaurant_public_id: "string",
            phone: "string",
            name: "string (optional, defaults to 'New Guest')",
            email: "string (optional)",
            age: "integer (optional, 1-99)",
            gender: "string (optional, male|female|other)",
            birth_date: "string (optional, format YYYY-MM-DD)",
            labels: {
              "favorite-dish": "string (optional)",
              "birthday-month": "string (optional)"
            }
          },
          optional_fields: [ "name", "email", "age", "gender", "birth_date", "labels" ],
          response_scenarios: [
            {
              label: "Success (Registered)",
              body: {
                success: true,
                message: "Customer registered successfully",
                customer: {
                  public_id: "cust_123",
                  name: "John Doe",
                    phone: "+1234567890",
                    email: "john@example.com",
                    age: 25,
                    gender: "male",
                    birth_date: "1999-12-31",
                    is_completed_review: false,
                    labels: [
                      {
                        id: 1,
                        custom_label_id: 1,
                        label: "Favorite Dish",
                        payload: "favorite-dish",
                        value: "Pizza"
                      }
                    ]
                  }
                }
              },
            {
              label: "Unauthorized",
              body: { error: "Invalid or expired API key" }
            }
          ]
        },
        {
          slug: "onboarding-customer-review",
          name: "Update Customer Review",
          description: "Creates or updates an existing customer review.",
          category: "onboarding",
          selection_mode: "none",
          method: "POST",
          path: "/api/v1/webhooks/onboarding/customer_review",
          payload_example: {
            restaurant_public_id: "string",
            customer_public_id: "string",
            star: 5,
            message: "Great food and service!",
            proof_img_url: "https://example.com/proof.jpg"
          },
          optional_fields: [ "star", "message", "proof_img_url" ],
          response_scenarios: [
            {
              label: "Success (Create or Update)",
              body: {
                success: true,
                message: "Customer review saved.",
                customer: {
                  public_id: "cust_123",
                  is_completed_review: true,
                  customer_review: {
                    star: 5,
                    message: "Great food and service!",
                    proof_img_url: "https://example.com/proof.jpg",
                    completed_at: "2026-04-15T10:00:00Z"
                  }
                }
              }
            },
            {
              label: "Validation Error",
              body: { success: false, message: "star must be an integer between 1 and 5" }
            },
            {
              label: "Customer Not Found",
              body: { success: false, message: "Customer not found." }
            },
            {
              label: "Unauthorized",
              body: { error: "Invalid or expired API key" }
            }
          ]
        }
      ].freeze
    end
  end
end
