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
              body: { exists: true, success: true, message: "Customer found" }
            },
            {
              label: "Success (Not Found)",
              body: { exists: false, success: true, message: "Customer not found" }
            },
            {
              label: "Unauthorized",
              body: { error: "Invalid or expired API key" }
            },
            {
              label: "Forbidden",
              body: { error: "You do not have access to this restaurant" }
            }
          ]
        },
        {
          slug: "onboarding-register",
          name: "Register Customer",
          description: "Creates a new customer record (or returns the existing one).",
          category: "onboarding",
          selection_mode: "none",
          method: "POST",
          path: "/api/v1/webhooks/onboarding/register",
          payload_example: {
            restaurant_public_id: "string",
            phone: "string",
            name: "string (optional, defaults to 'New Guest')",
            email: "string (optional)"
          },
          optional_fields: [ "name", "email" ],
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
                  email: "john@example.com"
                }
              }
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
