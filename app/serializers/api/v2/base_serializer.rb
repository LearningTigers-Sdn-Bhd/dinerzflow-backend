# frozen_string_literal: true

class Api::V2::BaseSerializer
  include Alba::Resource

  # Common normalization for V2
  Alba.backend = :json

  def safe_base_url(params)
    params[:base_url] || (Alba.respond_to?(:metadata) ? Alba.metadata[:base_url] : nil)
  end

  # Normalize timestamps to ISO8601
  def self.timestamp_attributes(*attrs)
    attrs.each do |attr|
      attribute attr do |resource|
        resource.send(attr)&.iso8601
      end
    end
  end
end
