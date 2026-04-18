# frozen_string_literal: true

module VoucherEndpoints
  module Definitions
    class Basic
      RESTAURANT_ID_PARAM = {
        name: "restaurant_id",
        type: "string",
        required: true,
        description: "The unique identifier of the restaurant"
      }.freeze

      ID_PARAM = {
        name: "id",
        type: "string",
        required: true,
        description: "The unique identifier of the voucher"
      }.freeze

      ENDPOINTS = [
        {
          slug: "vouchers-index",
          name: "List Vouchers",
          description: "Returns a paginated list of vouchers for the restaurant. Supports filtering by status, active_status, and search query.",
          category: "basic",
          method: "GET",
          path: "/api/v1/restaurants/:restaurant_id/vouchers",
          payload_example: nil,
          path_params: [ RESTAURANT_ID_PARAM ],
          query_params: [
            { name: "q", type: "string", required: false, description: "Search by name or code", example: "WELCOME10" },
            { name: "status", type: "string", required: false, description: "Filter by status", enum: %w[archived all active], default: "active" },
            { name: "active_status", type: "string", required: false, description: "Filter by active status", enum: %w[active inactive] },
            { name: "sort_by", type: "string", required: false, description: "Sort by field", enum: %w[created_at updated_at name code valid_from valid_until], default: "created_at" },
            { name: "sort_dir", type: "string", required: false, description: "Sort direction", enum: %w[asc desc], default: "desc" },
            { name: "page", type: "integer", required: false, description: "Page number", default: 1 },
            { name: "per_page", type: "integer", required: false, description: "Items per page", default: 10 }
          ],
          response_scenarios: [
            {
              label: "Success",
              body: {
                success: true,
                data: [
                  {
                    public_id: "vouch_abc123",
                    name: "Welcome Voucher",
                    code: "WELCOME10",
                    voucher_type: "percentage",
                    value: "10.0",
                    active_status: true,
                    is_public: false,
                    deleted_at: nil,
                    image_url: nil
                  }
                ],
                meta: { current_page: 1, total_pages: 1, total_count: 1 }
              }
            },
            {
              label: "Unauthorized",
              body: { success: false, message: "You need to sign in or sign up before continuing." }
            }
          ]
        },
        {
          slug: "vouchers-show",
          name: "Get Voucher",
          description: "Returns a single voucher by its public_id.",
          category: "basic",
          method: "GET",
          path: "/api/v1/restaurants/:restaurant_id/vouchers/:id",
          payload_example: nil,
          path_params: [ RESTAURANT_ID_PARAM, ID_PARAM ],
          response_scenarios: [
            {
              label: "Success",
              body: {
                success: true,
                data: {
                  public_id: "vouch_abc123",
                  name: "Welcome Voucher",
                  code: "WELCOME10",
                  voucher_type: "percentage",
                  value: "10.0",
                  active_status: true,
                  is_limited: false,
                  count_limit: nil,
                  distributed_count: 5,
                  available_count: nil,
                  max_redemption: 1,
                  is_public: false,
                  deleted_at: nil,
                  image_url: nil
                }
              }
            },
            {
              label: "Not Found",
              body: { success: false, message: "Voucher not found" }
            }
          ]
        },
        {
          slug: "vouchers-create",
          name: "Create Voucher",
          description: "Creates a new voucher for the restaurant.",
          category: "basic",
          method: "POST",
          path: "/api/v1/restaurants/:restaurant_id/vouchers",
          path_params: [ RESTAURANT_ID_PARAM ],
          payload_example: {
            voucher: {
              name: "string",
              code: "string",
              description: "string (optional)",
              voucher_type: "percentage | fixed",
              value: "decimal",
              active_status: "boolean",
              valid_from: "datetime (optional)",
              valid_until: "datetime (optional)",
              is_limited: "boolean",
              count_limit: "integer (optional, required if is_limited: true)",
              max_redemption: "integer (optional)",
              is_public: "boolean",
              image: "file (optional)"
            }
          },
          optional_fields: %w[voucher.description voucher.valid_from voucher.valid_until voucher.count_limit voucher.max_redemption voucher.image],
          response_scenarios: [
            {
              label: "Created",
              body: {
                success: true,
                data: {
                  id: 1,
                  public_id: "vouch_abc123",
                  name: "Welcome Voucher",
                  code: "WELCOME10",
                  description: nil,
                  voucher_type: "percentage",
                  value: "10.0",
                  active_status: true,
                  valid_from: nil,
                  valid_until: nil,
                  is_limited: false,
                  count_limit: nil,
                  distributed_count: 0,
                  available_count: nil,
                  max_redemption: 1,
                  is_public: false,
                  deleted_at: nil,
                  created_at: "2024-01-01T00:00:00.000Z",
                  updated_at: "2024-01-01T00:00:00.000Z",
                  image_url: nil
                }
              }
            },
            {
              label: "Validation Error",
              body: { success: false, message: "An error occurred", errors: [ "Name can't be blank", "Code has already been taken" ] }
            },
            {
              label: "Forbidden",
              body: { success: false, message: "You are not authorized to perform this action." }
            }
          ]
        },
        {
          slug: "vouchers-update",
          name: "Update Voucher",
          description: "Updates an existing voucher's attributes.",
          category: "basic",
          method: "PATCH",
          path: "/api/v1/restaurants/:restaurant_id/vouchers/:id",
          path_params: [ RESTAURANT_ID_PARAM, ID_PARAM ],
          payload_example: {
            voucher: {
              name: "string (optional)",
              description: "string (optional)",
              active_status: "boolean (optional)",
              valid_from: "datetime (optional)",
              valid_until: "datetime (optional)",
              is_limited: "boolean (optional)",
              count_limit: "integer (optional)",
              max_redemption: "integer (optional)",
              is_public: "boolean (optional)"
            }
          },
          optional_fields: %w[voucher.name voucher.description voucher.active_status voucher.valid_from voucher.valid_until voucher.is_limited voucher.count_limit voucher.max_redemption voucher.is_public],
          response_scenarios: [
            {
              label: "Success",
              body: {
                success: true,
                data: {
                  id: 1,
                  public_id: "vouch_abc123",
                  name: "Updated Voucher",
                  code: "WELCOME10",
                  description: nil,
                  voucher_type: "percentage",
                  value: "10.0",
                  active_status: true,
                  valid_from: nil,
                  valid_until: nil,
                  is_limited: false,
                  count_limit: nil,
                  distributed_count: 0,
                  available_count: nil,
                  max_redemption: 1,
                  is_public: false,
                  deleted_at: nil,
                  created_at: "2024-01-01T00:00:00.000Z",
                  updated_at: "2024-01-01T00:00:00.000Z",
                  image_url: nil
                }
              }
            },
            {
              label: "Not Found",
              body: { success: false, message: "Voucher not found" }
            },
            {
              label: "Forbidden",
              body: { success: false, message: "You are not authorized to perform this action." }
            }
          ]
        },
        {
          slug: "vouchers-archive",
          name: "Archive Voucher",
          description: "Soft-deletes (archives) a voucher. The voucher is hidden from active listings but not permanently removed.",
          category: "basic",
          method: "DELETE",
          path: "/api/v1/restaurants/:restaurant_id/vouchers/:id",
          path_params: [ RESTAURANT_ID_PARAM, ID_PARAM ],
          payload_example: nil,
          response_scenarios: [
            {
              label: "Success",
              body: { success: true, message: "Voucher archived successfully" }
            },
            {
              label: "Not Found",
              body: { success: false, message: "Voucher not found" }
            },
            {
              label: "Forbidden",
              body: { success: false, message: "You are not authorized to perform this action." }
            }
          ]
        },
        {
          slug: "vouchers-restore",
          name: "Restore Voucher",
          description: "Restores a previously archived voucher back to active status.",
          category: "basic",
          method: "PATCH",
          path: "/api/v1/restaurants/:restaurant_id/vouchers/:id/restore",
          path_params: [ RESTAURANT_ID_PARAM, ID_PARAM ],
          payload_example: nil,
          response_scenarios: [
            {
              label: "Success",
              body: { success: true, message: "Voucher restored successfully", data: { public_id: "vouch_abc123" } }
            },
            {
              label: "Not Found",
              body: { success: false, message: "Voucher not found" }
            }
          ]
        },
        {
          slug: "vouchers-force-delete",
          name: "Force Delete Voucher",
          description: "Permanently deletes a voucher. This action is irreversible. Restricted to system admins only.",
          category: "basic",
          method: "DELETE",
          path: "/api/v1/restaurants/:restaurant_id/vouchers/:id/force_delete",
          path_params: [ RESTAURANT_ID_PARAM, ID_PARAM ],
          payload_example: nil,
          response_scenarios: [
            {
              label: "Success",
              body: { success: true, message: "Voucher permanently deleted" }
            },
            {
              label: "Forbidden",
              body: { success: false, message: "You are not authorized to perform this action." }
            }
          ]
        },
        {
          slug: "vouchers-bulk-archive",
          name: "Bulk Archive Vouchers",
          description: "Archives multiple vouchers by their public_ids in a single request.",
          category: "basic",
          method: "POST",
          path: "/api/v1/restaurants/:restaurant_id/vouchers/bulk_archive",
          path_params: [ RESTAURANT_ID_PARAM ],
          payload_example: {
            ids: [ "vouch_abc123", "vouch_def456" ]
          },
          response_scenarios: [
            {
              label: "Success",
              body: { success: true, message: "2 voucher(s) archived successfully" }
            },
            {
              label: "Not Found",
              body: { success: false, message: "Vouchers not found: vouch_xyz" }
            },
            {
              label: "Forbidden",
              body: { success: false, message: "You are not authorized to perform this action." }
            }
          ]
        },
        {
          slug: "vouchers-bulk-restore",
          name: "Bulk Restore Vouchers",
          description: "Restores multiple archived vouchers by their public_ids in a single request.",
          category: "basic",
          method: "POST",
          path: "/api/v1/restaurants/:restaurant_id/vouchers/bulk_restore",
          path_params: [ RESTAURANT_ID_PARAM ],
          payload_example: {
            ids: [ "vouch_abc123", "vouch_def456" ]
          },
          response_scenarios: [
            {
              label: "Success",
              body: { success: true, message: "2 voucher(s) restored successfully" }
            },
            {
              label: "Not Found",
              body: { success: false, message: "Vouchers not found: vouch_xyz" }
            }
          ]
        },
        {
          slug: "vouchers-bulk-force-delete",
          name: "Bulk Force Delete Vouchers",
          description: "Permanently deletes multiple vouchers by their public_ids. Irreversible. Restricted to system admins only.",
          category: "basic",
          method: "DELETE",
          path: "/api/v1/restaurants/:restaurant_id/vouchers/bulk_force_delete",
          path_params: [ RESTAURANT_ID_PARAM ],
          payload_example: {
            ids: [ "vouch_abc123", "vouch_def456" ]
          },
          response_scenarios: [
            {
              label: "Success",
              body: { success: true, message: "2 voucher(s) permanently deleted" }
            },
            {
              label: "Forbidden",
              body: { success: false, message: "You are not authorized to perform this action." }
            }
          ]
        }
      ].freeze
    end
  end
end
