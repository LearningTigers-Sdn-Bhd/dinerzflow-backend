# frozen_string_literal: true

module Sortable
  extend ActiveSupport::Concern

  SORT_DIRECTIONS = %w[asc desc].freeze

  # Apply a safe ORDER BY to a scope using an allowlist of permitted columns.
  #
  # Simple columns (same table):
  #   scope = apply_sort(scope, permitted: %w[created_at name])
  #
  # Joined columns (cross-table) — pass a hash mapping the param value to the
  # fully-qualified SQL column and the association to join:
  #
  #   scope = apply_sort(
  #     scope,
  #     permitted: %w[created_at role],
  #     joined: { "name" => { join: :user, column: "users.name" } }
  #   )
  #
  # Falls back to `default_column` / `default_direction` when the param is
  # absent or not in either allowlist.
  def apply_sort(scope, permitted:, joined: {}, default_column: "created_at", default_direction: "desc")
    sort_by   = params[:sort_by]
    direction = SORT_DIRECTIONS.include?(params[:sort_order]&.downcase) ? params[:sort_order].downcase : default_direction

    if joined.key?(sort_by)
      cfg   = joined[sort_by]
      scope = scope.joins(cfg[:join]) unless scope.joins_values.include?(cfg[:join])
      table_name, col_name = cfg[:column].split(".")
      arel_col = Arel::Table.new(table_name)[col_name]
      arel_node = direction == "asc" ? arel_col.asc : arel_col.desc
      scope.order(arel_node)
    else
      column = permitted.include?(sort_by) ? sort_by : default_column
      scope.order(column => direction)
    end
  end
end
