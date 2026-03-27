# Authentication Modes

Request authentication is centralized via `RequestAuthenticator` and supports 3 modes:

- `jwt_only` (default): accepts Devise JWT bearer tokens.
- `api_key_only`: accepts API key bearer tokens (`df_sk_live_...`).
- `jwt_or_api_key`: accepts either JWT or API key bearer tokens.

## Current mode usage

- Base API controllers (`Api::V1::BaseController`) default to `jwt_only`.
- Webhooks (`Api::V1::Webhooks::BaseController`) use `api_key_only`.
- Voucher restaurant endpoints (`Api::V1::Restaurants::Vouchers::*`) use `jwt_or_api_key`.

## Header format

Use standard bearer auth header for both token types:

```http
Authorization: Bearer <token>
```
