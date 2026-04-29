# frozen_string_literal: true

module Users
  class PermissionMapService
    RESTAURANT_ROLE_VALUES = %w[owner admin member].freeze

    def initialize(user)
      @user = user
    end

    def call
      {
        system: {
          permissions: system_permissions
        },
        restaurants: restaurant_permissions
      }
    end

    private

    attr_reader :user

    def system_permissions
      permissions = []
      permissions << "restaurants:create" if allowed?(::Restaurants::RestaurantPolicy, Restaurant, :create?)
      permissions << "system:view_all_restaurants" if user.super_admin? || user.admin?
      permissions << "system:manage_users" if user.super_admin? || user.admin?
      permissions << "system:purge" if user.super_admin?
      permissions.sort
    end

    def restaurant_permissions
      accessible_restaurants.each_with_object({}) do |restaurant, permissions|
        permissions[restaurant.public_id] = build_restaurant_permissions(restaurant)
      end
    end

    def accessible_restaurants
      @accessible_restaurants ||= ::Restaurants::RestaurantPolicy::Scope
        .new(user, Restaurant.includes(:restaurant_users, :restaurant_features))
        .resolve
        .includes(:restaurant_users, :restaurant_features)
    end

    def build_restaurant_permissions(restaurant)
      {
        role: restaurant_role_for(restaurant),
        permissions: permissions_for(restaurant),
        manageable_roles: manageable_roles_for(restaurant),
        assignable_roles: assignable_roles_for(restaurant)
      }
    end

    def permissions_for(restaurant)
      section = restaurant.sections.build
      table = Table.new(section: section)
      customer = restaurant.customers.build
      voucher = restaurant.vouchers.build
      voucher_batch = restaurant.voucher_batches.build
      recommendation = restaurant.restaurant_recommendations.build

      # Check if features are enabled
      is_table_reservation_enabled = restaurant.restaurant_features.enabled.exists?(feature: :table_reservation)
      is_pos_enabled = restaurant.restaurant_features.enabled.exists?(feature: :pos_system_integration)
      is_surprise_mechanics_enabled = restaurant.restaurant_features.enabled.exists?(feature: :surprise_mechanics)

      feature_record = restaurant.restaurant_features.find_by(feature: :table_reservation) ||
        restaurant.restaurant_features.build(feature: :table_reservation)
      custom_label = restaurant.custom_labels.build

      permissions = []

      # Feature Access Permissions
      permissions << "feature:table_reservation" if is_table_reservation_enabled
      permissions << "feature:pos_system_integration" if is_pos_enabled
      permissions << "feature:surprise_mechanics" if is_surprise_mechanics_enabled

      permissions << "restaurant:view" if allowed?(::Restaurants::RestaurantPolicy, restaurant, :show?)
      permissions << "restaurant:update" if allowed?(::Restaurants::RestaurantPolicy, restaurant, :update?)
      permissions << "restaurant:archive" if allowed?(::Restaurants::RestaurantPolicy, restaurant, :destroy?)
      permissions << "restaurant:purge" if allowed?(::Restaurants::RestaurantPolicy, restaurant, :force_delete?)

      permissions << "members:view" if allowed?(::Restaurants::RestaurantUserPolicy, restaurant, :index?)
      permissions << "members:create" if assignable_roles_for(restaurant).any?
      permissions << "members:update" if manageable_roles_for(restaurant).any?
      permissions << "members:remove" if manageable_roles_for(restaurant).any?

      # Vouchers: Main Feature (Always enabled logic-wise, restricted by role)
      permissions << "vouchers:view" if allowed?(::Restaurants::VoucherPolicy, voucher, :index?)
      permissions << "vouchers:create" if allowed?(::Restaurants::VoucherPolicy, voucher, :create?)
      permissions << "vouchers:update" if allowed?(::Restaurants::VoucherPolicy, voucher, :update?)
      permissions << "vouchers:archive" if allowed?(::Restaurants::VoucherPolicy, voucher, :destroy?)
      permissions << "vouchers:purge" if allowed?(::Restaurants::VoucherPolicy, voucher, :force_delete?)
      permissions << "vouchers:distribute" if allowed?(::Restaurants::VoucherPolicy, voucher, :distribute?)
      permissions << "vouchers:redeem" if allowed?(::Restaurants::VoucherPolicy, voucher, :redeem?)

      permissions << "voucher_batches:resend" if allowed?(::Restaurants::VoucherBatchPolicy, voucher_batch, :resend?)

      permissions << "customers:view" if allowed?(::Restaurants::CustomerPolicy, customer, :index?)
      permissions << "customers:create" if allowed?(::Restaurants::CustomerPolicy, customer, :create?)
      permissions << "customers:update" if allowed?(::Restaurants::CustomerPolicy, customer, :update?)
      permissions << "customers:archive" if allowed?(::Restaurants::CustomerPolicy, customer, :destroy?)
      permissions << "customers:purge" if allowed?(::Restaurants::CustomerPolicy, customer, :force_delete?)

      # Table Reservation Feature Gating
      if is_table_reservation_enabled
        permissions << "sections:view" if allowed?(::Restaurants::SectionPolicy, section, :index?)
        permissions << "sections:create" if allowed?(::Restaurants::SectionPolicy, section, :create?)
        permissions << "sections:update" if allowed?(::Restaurants::SectionPolicy, section, :update?)
        permissions << "sections:delete" if allowed?(::Restaurants::SectionPolicy, section, :destroy?)

        permissions << "tables:view" if allowed?(::Restaurants::TablePolicy, table, :index?)
        permissions << "tables:create" if allowed?(::Restaurants::TablePolicy, table, :create?)
        permissions << "tables:update" if allowed?(::Restaurants::TablePolicy, table, :update?)
        permissions << "tables:delete" if allowed?(::Restaurants::TablePolicy, table, :destroy?)

        permissions << "reservations:view" if allowed?(::Restaurants::ReservationPolicy, restaurant, :index?)
        permissions << "reservations:create" if allowed?(::Restaurants::ReservationPolicy, restaurant, :create?)
        permissions << "reservations:update" if allowed?(::Restaurants::ReservationPolicy, restaurant, :update?)
        permissions << "reservations:cancel" if allowed?(::Restaurants::ReservationPolicy, restaurant, :destroy?)
      end

      permissions << "reservations:configure" if allowed?(::Restaurants::RestaurantFeaturePolicy, feature_record, :update?)

      # Recommendations: Core Feature
      permissions << "recommendations:view" if allowed?(::Restaurants::RestaurantRecommendationPolicy, recommendation, :index?)
      permissions << "recommendations:create" if allowed?(::Restaurants::RestaurantRecommendationPolicy, recommendation, :create?)
      permissions << "recommendations:update" if allowed?(::Restaurants::RestaurantRecommendationPolicy, recommendation, :update?)
      permissions << "recommendations:delete" if allowed?(::Restaurants::RestaurantRecommendationPolicy, recommendation, :destroy?)
      permissions << "recommendations:reorder" if allowed?(::Restaurants::RestaurantRecommendationPolicy, recommendation, :reorder?)

      # NOTE: surprise_mechanics is not yet implemented, so no permissions are granted here yet.

      # POS Integration permissions
      if is_pos_enabled
        permissions << "pos_integration:view" if allowed?(::Restaurants::PosIntegrationPolicy, restaurant, :show?)
        permissions << "pos_integration:update" if allowed?(::Restaurants::PosIntegrationPolicy, restaurant, :update?)
        permissions << "pos_integration:sync" if allowed?(::Restaurants::PosIntegrationPolicy, restaurant, :sync?)
        permissions << "pos_integration:unsync" if allowed?(::Restaurants::PosIntegrationPolicy, restaurant, :unsync?)

        # Derived from feature config for webhooks
        if ::PosIntegrations::FeatureGate.voucher_webhook_redemption_enabled?(restaurant)
          permissions << "pos_integration:webhook_redeem_vouchers"
        end
      end

      permissions << "webhook_integrations:view" if allowed?(::Restaurants::WebhookIntegrationPolicy, restaurant, :index?)
      permissions << "webhook_integrations:update" if allowed?(::Restaurants::WebhookIntegrationPolicy, restaurant, :update?)

      permissions << "restaurant:transfer_ownership" if restaurant_role_for(restaurant) == "owner"

      permissions << "custom_labels:view" if allowed?(::Restaurants::CustomLabelPolicy, custom_label, :index?)
      permissions << "custom_labels:manage" if allowed?(::Restaurants::CustomLabelPolicy, custom_label, :update?)

      permissions << "feature_toggles:view" if allowed?(::Restaurants::RestaurantFeaturePolicy, restaurant, :index?)
      permissions << "feature_toggles:manage" if allowed?(::Restaurants::RestaurantFeaturePolicy, restaurant, :update?)

      permissions.sort
    end

    def restaurant_role_for(restaurant)
      return "owner" if system_staff?

      restaurant.restaurant_users.find { |membership| membership.user_id == user.id }&.role
    end

    def manageable_roles_for(restaurant)
      return RESTAURANT_ROLE_VALUES if system_staff?

      case membership_role_for(restaurant)
      when "owner"
        %w[admin member]
      when "admin"
        %w[member]
      else
        []
      end
    end

    def assignable_roles_for(restaurant)
      return RESTAURANT_ROLE_VALUES if system_staff?

      case membership_role_for(restaurant)
      when "owner"
        %w[owner admin member]
      when "admin"
        %w[member]
      else
        []
      end
    end

    def membership_role_for(restaurant)
      restaurant.restaurant_users.find { |membership| membership.user_id == user.id }&.role
    end

    def system_staff?
      user.super_admin? || user.admin?
    end

    def allowed?(policy_class, record, action)
      policy_class.new(user, record).public_send(action)
    end
  end
end
