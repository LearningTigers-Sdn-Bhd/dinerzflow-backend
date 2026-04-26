# frozen_string_literal: true

class Api::V2::BaseSerializer
  include Alba::Resource

  # Common normalization for V2
  Alba.backend = :json

  # Decouple keys: use camelCase for JSON keys (standard in many V2 APIs, 
  # but if user prefers snake_case, I should check first. 
  # Checklist doesn't specify casing, but "decouple" implies we can transform).
  # For now, I'll stick to snake_case but keep it explicit.
  
  # Normalize timestamps to ISO8601
  def self.timestamp_attributes(*attrs)
    attrs.each do |attr|
      attribute attr do |resource|
        resource.send(attr)&.iso8601
      end
    end
  end
end
