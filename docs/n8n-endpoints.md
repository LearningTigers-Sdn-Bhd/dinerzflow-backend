# n8n Webhook Endpoints Documentation

This document outlines the centralized webhook endpoints available for external integrations (like n8n). All endpoints are prefixed with `/api/v1/webhooks`.

---

## 1. Onboarding

### Validate Customer
Checks if a customer exists in the system based on their phone number.
- **Endpoint:** `POST /api/v1/webhooks/onboarding/validate_customer`
- **Payload:**
```json
{
  "restaurant_public_id": "string",
  "phone": "string"
}
```
- **Response:** `{ "exists": true|false, "success": true, "message": "..." }`

---

## 2. Vouchers

### Auto Distribute Single Voucher
Assigns a specific voucher to a customer. **Note:** The voucher is validated *before* the customer is onboarded. If the voucher is missing or inactive, no customer record is created.
- **Endpoint:** `POST /api/v1/webhooks/vouchers/auto_distribute`
- **Payload:**
```json
{
  "restaurant_public_id": "string",
  "phone": "string",
  "name": "string (optional)",
  "email": "string (optional)",
  "voucher_code": "string (either voucher_code or voucher_id is required)",
  "voucher_id": "integer (optional)"
}
```
- **Error Responses:** 
  - `Voucher not found or inactive (Code: XYZ).`
  - `Voucher not found or inactive (ID: 123).`

### Auto Distribute All Active Vouchers
Assigns all currently active vouchers for the restaurant to a customer. **Note:** If the restaurant has no active vouchers, the request fails with a `422` and no customer record is created.
- **Endpoint:** `POST /api/v1/webhooks/vouchers/auto_distribute_all`
- **Payload:**
```json
{
  "restaurant_public_id": "string",
  "phone": "string",
  "name": "string (optional)",
  "email": "string (optional)"
}
```
- **Error Response:** `No active vouchers available for distribution at this restaurant.`

### Fetch Customer Vouchers
Retrieves all redeemable vouchers currently held by a customer.
- **Endpoint:** `POST /api/v1/webhooks/vouchers/fetch_customer_vouchers`
- **Payload:**
```json
{
  "restaurant_public_id": "string",
  "phone": "string (either phone or public_id is required)",
  "public_id": "string (alternative to phone, customer's public ID)"
}
```

---

## 3. Reservations

### Book Init (Customer Check)
A reservation-specific check to see if a customer exists before proceeding with booking.
- **Endpoint:** `POST /api/v1/webhooks/reservations/book_init`
- **Payload:**
```json
{
  "restaurant_public_id": "string",
  "phone": "string"
}
```

### Auto Book Table
Finds and books available table(s) based on the requested parameters.
- **Endpoint:** `POST /api/v1/webhooks/reservations/auto_book`
- **Payload:**
```json
{
  "restaurant_public_id": "string",
  "customer": {
    "phone": "string",
    "name": "string",
    "email": "string (optional)"
  },
  "reservation": {
    "party_size": 2,
    "date": "YYYY-MM-DD",
    "shift": "Breakfast|Lunch|Dinner",
    "preferred_time": "HH:MM (optional)",
    "breakfast_preferred_time": "HH:MM (optional)",
    "lunch_preferred_time": "HH:MM (optional)",
    "dinner_preferred_time": "HH:MM (optional)",
    "notes": "string (optional)"
  }
}
```
- **Logic Behavior:**
  - **Exact Match**: If `preferred_time` (or any of the shift-specific preferred time keys) is provided, the API checks **only** that specific time slot. If unavailable or outside restaurant operating hours, it returns an error.
  - **Consolidation**: If multiple preferred time keys are sent, they are prioritized in order: `preferred_time` > `breakfast` > `lunch` > `dinner`.
  - **First Available**: If all preferred time parameters are omitted, the API searches from the start of the `shift` (or 30 mins from now) in 15-minute intervals to find the first available slot.
  - **Shift Overriding**: If a preferred time is provided, the system will automatically detect and use the correct `shift` configuration for that time, overriding the `shift` parameter if they mismatch.

### Fetch Active Bookings
Retrieves all upcoming active reservations for a customer.
- **Endpoint:** `POST /api/v1/webhooks/reservations/fetch`
- **Payload:**
```json
{
  "restaurant_public_id": "string",
  "phone": "string"
}
```

### Cancel Booking
Cancels a specific reservation.
- **Endpoint:** `PATCH /api/v1/webhooks/reservations/cancel`
- **Payload:**
```json
{
  "restaurant_public_id": "string",
  "id": "integer (reservation ID)"
}
```

---
*Note: Ensure `restaurant_public_id` is always passed as it scopes all operations to the correct venue.*

## General Response Pattern
All webhook endpoints return a **`200 OK`** (or `201 Created` for new bookings) even if the internal operation fails (e.g., voucher not found). External systems should rely on the `success` boolean field in the JSON response to determine the outcome.

### Success Response
```json
{
  "success": true,
  "public_id": "...",
  "message": "Voucher successfully distributed to 60123456789."
}
```

### Failure Response
```json
{
  "success": false,
  "message": "Specific error message explaining the failure."
}
```
