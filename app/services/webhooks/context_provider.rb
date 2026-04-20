# frozen_string_literal: true

module Webhooks
  class ContextProvider
    def self.call(context_key, restaurant)
      return nil if context_key.nil?

      case context_key.to_sym
      when :active_vouchers
        { active_vouchers: active_vouchers_payload(restaurant) }
      when :custom_labels
        { custom_labels: custom_labels_payload(restaurant) }
      else
        nil
      end
    end

    private

    def self.active_vouchers_payload(restaurant)
      restaurant.vouchers.active.map do |v|
        {
          public_id: v.public_id,
          name: v.name,
          code: v.code,
          description: v.description
        }
      end
    end

    def self.custom_labels_payload(restaurant)
      restaurant.custom_labels.map do |label|
        {
          public_id: label.payload,
          name: label.label,
          description: label.payload
        }
      end
    end
  end
end
