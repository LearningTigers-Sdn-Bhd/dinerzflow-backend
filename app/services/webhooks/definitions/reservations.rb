# frozen_string_literal: true

module Webhooks
  module Definitions
    class Reservations
      ENDPOINTS = [
        {
          slug: "reservations-book-init",
          name: "Book Init (Customer Check)",
          description: "A reservation-specific check to see if a customer exists before proceeding with booking.",
          category: "reservations",
          selection_mode: "none",
          method: "POST",
          path: "/api/v1/webhooks/reservations/book_init",
          payload_example: {
            restaurant_public_id: "string",
            phone: "string"
          },
          response_scenarios: [
            {
              label: "Success",
              body: { exists: true, name: "John Doe", success: true, message: "Customer is valid for booking" }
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
          slug: "reservations-auto-book",
          name: "Auto Book Table",
          description: "Finds and books available table(s) based on the requested parameters.",
          category: "reservations",
          selection_mode: "none",
          method: "POST",
          path: "/api/v1/webhooks/reservations/auto_book",
          payload_example: {
            restaurant_public_id: "string",
            customer: {
              phone: "string",
              name: "string (optional, defaults to 'New Guest')",
              email: "string (optional)",
              age: "integer (optional, 1-99)",
              gender: "string (optional, male|female|other)"
            },
            reservation: {
              party_size: 2,
              date: "YYYY-MM-DD (restaurant local business date)",
              shift: "Breakfast|Lunch|Dinner",
              preferred_time: "HH:MM (optional)",
              breakfast_preferred_time: "HH:MM (optional)",
              lunch_preferred_time: "HH:MM (optional)",
              dinner_preferred_time: "HH:MM (optional)",
              notes: "string (optional)"
            }
          },
          optional_fields: [
            "customer.name",
            "customer.email",
            "customer.age",
            "customer.gender",
            "reservation.preferred_time",
            "reservation.breakfast_preferred_time",
            "reservation.lunch_preferred_time",
            "reservation.dinner_preferred_time",
            "reservation.notes"
          ],
          response_scenarios: [
            {
              label: "Success (Booked)",
              body: {
                success: true,
                message: "Reservation created successfully",
                reservation: {
                  id: "res_abc",
                  date: "2026-03-26",
                  time: "19:00",
                  party_size: 2
                }
              }
            },
            {
              label: "Error (No Availability)",
              body: { success: false, message: "No tables available for the requested time" }
            },
            {
              label: "Unauthorized",
              body: { error: "Invalid or expired API key" }
            }
          ]
        },
        {
          slug: "reservations-fetch",
          name: "Fetch Active Bookings",
          description: "Retrieves all upcoming active reservations for a customer.",
          category: "reservations",
          selection_mode: "reference",
          method: "POST",
          path: "/api/v1/webhooks/reservations/fetch",
          payload_example: {
            restaurant_public_id: "string",
            phone: "string"
          },
          response_scenarios: [
            {
              label: "Success",
              body: {
                success: true,
                message: "Fetched 1 active booking",
                public_ids: [ "res_123" ],
                data: [ { id: "res_123", label: "March 26, 2026 : 19:00" } ]
              }
            },
            {
              label: "Empty Result",
              body: { success: true, message: "No active bookings found", public_ids: [], data: [] }
            }
          ]
        },
        {
          slug: "reservations-cancel",
          name: "Cancel Booking",
          description: "Cancels a specific reservation.",
          category: "reservations",
          selection_mode: "single",
          method: "PATCH",
          path: "/api/v1/webhooks/reservations/cancel",
          payload_example: {
            restaurant_public_id: "string",
            id: "integer (reservation ID)"
          },
          response_scenarios: [
            {
              label: "Success",
              body: { success: true, message: "Reservation cancelled successfully" }
            },
            {
              label: "Error (Already Cancelled)",
              body: { success: false, message: "This reservation has already been cancelled" }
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
