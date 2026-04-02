# frozen_string_literal: true

module DatetimeContract
  extend ActiveSupport::Concern

  ISO8601_WITH_OFFSET_REGEX = /\A\d{4}-\d{2}-\d{2}T\d{2}:\d{2}(?::\d{2}(?:\.\d{1,6})?)?(?:Z|[+-]\d{2}:\d{2})\z/.freeze

  private

  def validate_iso8601_with_offset!(value:, field:)
    return true if value.blank?
    return true if value.is_a?(Time) || value.is_a?(DateTime) || value.is_a?(ActiveSupport::TimeWithZone)

    normalized = value.to_s.strip
    return true if normalized.match?(ISO8601_WITH_OFFSET_REGEX)

    render_error(
      message: "#{field} must be ISO8601 with timezone offset (use Z or +/-HH:MM)",
      status: :unprocessable_content
    )
    false
  end
end
