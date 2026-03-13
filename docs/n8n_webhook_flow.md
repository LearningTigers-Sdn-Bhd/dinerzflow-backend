# DinerzFlow WhatsApp Booking Integration Flow

This document illustrates the data flow between a WhatsApp User, the n8n automation layer, and the DinerzFlow Backend API.

## High-Level Architecture

The integration utilizes n8n as middleware to interpret user intents via WhatsApp, serve interactive Mini App forms, and communicate securely with the DinerzFlow webhook endpoints.

```text
+----------------+          +-------------------+          +---------------------------+
|                |          |                   |          |                           |
| WhatsApp User  +<-------->+    n8n Workflow   +<-------->+ DinerzFlow Backend API    |
|                |          |                   |          |                           |
+-------+--------+          +---------+---------+          +-------------+-------------+
        |                             |                                  |
        |                             |                                  |
        |================================================================|
        |                  SCENARIO 1: AUTO-BOOKING                      |
        |================================================================|
        |                             |                                  |
        |  1. "Book a table"          |                                  |
        |---------------------------->|                                  |
        |                             |  2. POST /book_init_reservation  |
        |                             |     ?phone=+1234567890           |
        |                             |--------------------------------->|
        |                             |                                  |
        |                             |  3. JSON Response (exists: T/F)  |
        |                             |<---------------------------------|
        |                             |                                  |
        |  4. Sends Booking Form      |                                  |
        |     (Skips Name if exists)  |                                  |
        |<----------------------------|                                  |
        |                             |                                  |
        |  5. Submits Form (Params)   |                                  |
        |---------------------------->|  6. POST /auto_book_reservation  |
        |                             |--------------------------------->|
        |                             |                                  |
        |                             |  7. JSON Response (Message)      |
        |                             |<---------------------------------|
        |  8. Forwards Message        |                                  |
        |<----------------------------|                                  |
        |                             |                                  |
        |                             |                                  |
        |================================================================|
        |                  SCENARIO 2: CANCELLATION                      |
        |================================================================|
        |                             |                                  |
        |  7. "Cancel my booking"     |                                  |
        |---------------------------->|                                  |
        |                             |  8. GET /fetch_reservations      |
        |                             |     ?phone=+1234567890           |
        |                             |--------------------------------->|
        |                             |                                  |
        |                             |  9. JSON Response (Active List)  |
        |                             |<---------------------------------|
        |  10. Sends Cancel Form      |                                  |
        |      (with reservation list)|                                  |
        |<----------------------------|                                  |
        |                             |                                  |
        |  11. Submits Form (Select ID|                                  |
        |---------------------------->|  12. PATCH /cancel_reservation   |
        |                             |      ?id=123                     |
        |                             |--------------------------------->|
        |                             |                                  |
        |                             |  13. JSON Response (Message)     |
        |                             |<---------------------------------|
        |  14. Forwards Message       |                                  |
        |<----------------------------|                                  |
        |                             |                                  |
+-------+--------+          +---------+---------+          +-------------+-------------+
```

## Endpoints Detailed

### 1. Auto-Book Reservation
- **Endpoint**: `POST /api/v1/restaurants/:restaurant_id/auto_book_reservation`
- **Purpose**: Creates a new customer (if missing) and automatically finds the best fit or combined tables for the given party size and time.
- **n8n Action**: Triggered after the user fills out the WhatsApp Mini App booking form.

### 2. Fetch Active Reservations
- **Endpoint**: `GET /api/v1/restaurants/:restaurant_id/fetch_reservations?phone=:phone`
- **Purpose**: Retrieves a list of future, active reservations associated with the user's phone number. Formatted specifically for dropdown menus (`{ id: 1, label: "March 10, 2026 : 19:00 - 20:30" }`).
- **n8n Action**: Triggered when the user expresses intent to cancel. n8n uses this data to populate the selection in the Cancellation Mini App form.

### 3. Cancel Reservation
- **Endpoint**: `PATCH /api/v1/restaurants/:restaurant_id/cancel_reservation?id=:reservation_id`
- **Purpose**: Updates the status of the selected reservation to `cancelled` and returns a professional confirmation message.
- **n8n Action**: Triggered after the user selects a reservation to cancel from the Mini App form.
