# frozen_string_literal: true

module Webhooks
  module Definitions
    class Recommendations
      RESTAURANT_ID_QUERY_PARAM = {
        name: "restaurant_id",
        type: "string",
        required: true,
        description: "Restaurant identifier. Accepts internal ID or public_id.",
        example: "50 | rest-abc123"
      }.freeze

      PHONE_QUERY_PARAM = {
        name: "phone",
        type: "string",
        required: false,
        description: "Optional customer phone number used internally for future loyalty-aware recommendation handling. The response does not expose customer data.",
        example: "+60123456789"
      }.freeze

      ENDPOINTS = [
        {
          slug: "recommendations-list",
          name: "List Restaurant Recommendations",
          description: "Retrieves all recommendation media entries for a restaurant (image returns image_url, pdf returns document_url).",
          category: "recommendations",
          selection_mode: "none",
          method: "GET",
          path: "/api/v1/webhooks/recommendations",
          payload_example: nil,
          query_params: [ RESTAURANT_ID_QUERY_PARAM, PHONE_QUERY_PARAM ],
          response_scenarios: [
            {
              label: "Success (Image)",
              body: {
                success: true,
                data: [
                  {
                    public_id: "rec_abc123",
                    name: "Chef Special",
                    media_type: "image",
                    message: "Try our chef special",
                    image_url: "recommendations/token",
                    created_at: "2026-01-01T00:00:00Z",
                    updated_at: "2026-01-02T00:00:00Z"
                  }
                ]
              }
            },
            {
              label: "Success (PDF)",
              body: {
                success: true,
                data: [
                  {
                    public_id: "rec_def456",
                    name: "Lunch Promo PDF",
                    media_type: "pdf",
                    message: "Limited lunch promo",
                    document_url: "https://api.example.com/rails/active_storage/blobs/.../lunch-promo.pdf",
                    created_at: "2026-01-03T00:00:00Z",
                    updated_at: "2026-01-03T00:00:00Z"
                  }
                ]
              }
            },
            {
              label: "Validation Error",
              body: { success: false, message: "restaurant_id param is required" }
            },
            {
              label: "Not Found",
              body: { success: false, message: "Restaurant not found" }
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
