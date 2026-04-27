# frozen_string_literal: true

module V2
  module LifecycleManagement
    extend ActiveSupport::Concern

    included do
      enum :lifecycle_state, {
        active: "active",
        archived: "archived"
      }, default: "active", prefix: :lifecycle

      scope :lifecycle_active, -> { where(lifecycle_state: :active) }
      scope :lifecycle_archived, -> { where(lifecycle_state: :archived) }

      before_save :sync_deleted_at_with_lifecycle_state, if: :lifecycle_state_changed?
    end

    def archive
      update(lifecycle_state: :archived)
    end

    def archive!
      update!(lifecycle_state: :archived)
    end

    def restore
      update(lifecycle_state: :active)
    end

    def restore!
      update!(lifecycle_state: :active)
    end

    def archived?
      lifecycle_state == "archived"
    end

    def active?
      lifecycle_state == "active"
    end

    private

    def sync_deleted_at_with_lifecycle_state
      return unless respond_to?(:deleted_at)
      return unless respond_to?(:deleted_at=)

      if active?
        self.deleted_at = nil
      elsif archived?
        self.deleted_at ||= Time.current
      end
    end
  end
end
