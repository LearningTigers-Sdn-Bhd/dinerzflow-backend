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

### Register Customer
Creates a new customer record (or returns the existing one).
- **Endpoint:** `POST /api/v1/webhooks/onboarding/register`
- **Payload:**
```json
{
  "restaurant_public_id": "string",
  "phone": "string",
  "name": "string (optional, defaults to 'New Guest')",
  "email": "string (optional)"
}
```
- **Response:** `{ "success": true, "message": "...", "customer": { "public_id": "...", "name": "...", "phone": "...", "email": "..." } }`

---

## 2. Vouchers

### Voucher Object Structure
Used in `bulk_distribute` and `fetch_customer_vouchers`.
```json
{
  "public_id": "string",
  "distributed_at": "ISO8601 string",
  "voucher": {
    "name": "string",
    "code": "string",
    "voucher_type": "string",
    "value": "string",
    "description": "string",
    "valid_until": "YYYY-MM-DD"
  },
  "available_redemptions": 1
}
```

### Auto Distribute Single Voucher
Assigns a specific voucher to a customer.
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
- **Response:** `{ "success": true, "public_id": "...", "message": "..." }`

### Auto Distribute All Active Vouchers
Assigns all currently active vouchers for the restaurant to a customer.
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
- **Response:** `{ "success": true, "public_ids": ["...", "..."], "message": "..." }`

### Bulk Distribute Vouchers
Assigns multiple specific vouchers to a customer at once.
- **Endpoint:** `POST /api/v1/webhooks/vouchers/bulk_distribute`
- **Payload:**
```json
{
  "restaurant_public_id": "string",
  "phone": "string",
  "name": "string (optional)",
  "email": "string (optional)",
  "voucher_codes": ["string"],
  "voucher_ids": ["integer"]
}
```
- **Response:** `{ "success": true, "message": "...", "vouchers": ["public_id_1", "public_id_2"], "customer_phone": "..." }`

### Fetch Customer Vouchers
Retrieves all redeemable vouchers currently held by a customer.
- **Endpoint:** `POST /api/v1/webhooks/vouchers/fetch_customer_vouchers`
- **Payload:**
```json
{
  "restaurant_public_id": "string",
  "phone": "string (either phone, public_id, or id is required)",
  "public_id": "string (alternative to phone, customer's public ID)",
  "id": "integer (alternative to phone, customer's internal ID)"
}
```
- **Response:** `{ "success": true, "message": "...", "vouchers": [ {VoucherObject}, ... ] }`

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
