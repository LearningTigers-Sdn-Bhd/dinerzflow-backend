# frozen_string_literal: true

module V2
  module PublicIdGenerator
    extend ActiveSupport::Concern

    included do
      before_validation :generate_public_id, on: :create
      validates :public_id, presence: true, uniqueness: true, if: -> { respond_to?(:public_id) }
    end

    private

    def generate_public_id
      return unless respond_to?(:public_id=)
      return if public_id.present?

      self.public_id = SecureRandom.uuid
    end
  end
end
