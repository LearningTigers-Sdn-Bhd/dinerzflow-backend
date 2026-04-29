# frozen_string_literal: true

namespace :v2 do
  # 1. Auth, Identity, and Sessions
  scope :auth do
    devise_scope :user do
      post "login", to: "users/sessions#create", as: :v2_user_session, defaults: { format: :json }, warden_strategies: [ :jwt, :database_authenticatable ]
      delete "logout", to: "users/sessions#destroy", as: :v2_destroy_user_session, defaults: { format: :json }, warden_strategies: [ :jwt ]
      post "register", to: "users/registrations#create", as: :v2_user_registration, defaults: { format: :json }
    end
    post "refresh", to: "users/refresh#create"
  end

  resource :me, only: [ :show, :update ], controller: "users/me" do
    get :permission, controller: "users/permissions", action: :show
    resources :sessions, only: [ :index, :destroy ], controller: "users/user_sessions"
  end

  resources :api_keys, only: [ :index, :create, :destroy ], controller: "api_keys/api_keys" do
    member do
      post :reveal
    end
  end

  # 2. Dashboard
  namespace :dashboard do
    get "overview", to: "overviews#index"
  end

  # 3. Restaurants Management
  resources :restaurants, only: [ :index, :show, :create, :update, :destroy ], controller: "restaurants/restaurants" do
    collection do
      patch "bulk/lifecycle", to: "restaurants/restaurants#bulk_lifecycle"
      post "bulk/purge", to: "restaurants/restaurants#bulk_purge"
    end

    member do
      post :purge, to: "restaurants/restaurants#purge"
    end

    resources :features, only: [ :index, :show, :update, :destroy ], controller: "restaurants/features", param: :feature
    resources :custom_labels, only: [ :index ], controller: "restaurants/custom_labels", path: "custom-labels"

    namespace :pos_integrations, path: "pos-integrations" do
      resource :config, only: [ :show, :update ], controller: :configs
      post "health-check", to: "core_integrations#health_check"
      post "sync-customers", to: "core_integrations#sync_customers"
      post "toggle-webhooks", to: "core_integrations#toggle_webhooks"
      post "subscribe-realtime", to: "core_integrations#subscribe_realtime"
      delete "unsubscribe-realtime", to: "core_integrations#unsubscribe_realtime"
    end

    member do
      get "available-users", to: "restaurants/available_users#index"
      post :members, to: "restaurants/members#create"
    end
  end

  resources :restaurant_memberships, only: [ :index, :show, :create, :update, :destroy ], controller: "restaurants/restaurant_memberships"

  # 4. Restaurant Integration Metadata
  resources :webhook_integrations, only: [ :index, :update ], controller: :webhook_integrations, path: "webhook-integrations", param: :feature

  # 5. Vouchers Management
  resources :voucher_batches, only: [ :index, :show ], controller: "vouchers/batches", path: "vouchers/batches" do
    member do
      post :resends, to: "vouchers/batches#resend"
    end

    collection do
      post "bulk-resends", to: "vouchers/batches#bulk_resend"
    end
  end

  resources :vouchers, only: [ :index, :show, :create, :update, :destroy ], controller: "vouchers/vouchers" do
    collection do
      get :verify, to: "vouchers/verification#show"
      get :analytics, to: "vouchers/analytics#index"
      get "ownership-checks", to: "vouchers/ownership_checks#index"
      get "customer-vouchers", to: "vouchers/customer_vouchers#index"
      post :distributions, to: "vouchers/distributions#create"
      patch "bulk/lifecycle", to: "vouchers/vouchers#bulk_lifecycle"
      patch "bulk/visibility", to: "vouchers/vouchers#bulk_visibility"
      post "bulk/purge", to: "vouchers/vouchers#bulk_purge"
    end

    member do
      post :purge, to: "vouchers/vouchers#purge"
      resources :redemptions, only: [ :create ], controller: "vouchers/redemptions" do
        collection do
          get :prepare, action: :status
          post :prepare
          delete :prepare, action: :cancel_prepare
        end
      end
    end
  end

  # 6. Customers and CRM
  resources :customers, only: [ :index, :show, :create, :update, :destroy ], controller: "customers/customers" do
    collection do
      patch "bulk/lifecycle", to: "customers/customers#bulk_lifecycle"
      post "bulk/purge", to: "customers/customers#bulk_purge"
    end

    member do
      post :purge, to: "customers/customers#purge"
      put "labels/:custom_label_id", to: "customers/labels#update"
      delete "labels/:custom_label_id", to: "customers/labels#destroy"
      get :timeline, to: "customers/timeline#index"
      post :timeline, to: "customers/timeline#create"
      get "loyalty-points", to: "customers/loyalty_points#index"
      get :reviews, to: "customers/reviews#index"
      get "reviews/:review_id", to: "customers/reviews#show"
    end
  end

  # 7. Spreadsheet Operations
  namespace :spreadsheet do
    resources :customer_exports, only: [ :index, :show, :create ], controller: :customer_exports, path: "customer-exports"
    resources :customer_imports, only: [ :create ], controller: :customer_imports, path: "customer-imports"
    resources :customer_import_validations, only: [ :create ], controller: :customer_import_validations, path: "customer-imports/validations"
  end

  # 8. Tables
  namespace :tables do
    namespace :management do
      resource :reservation_settings, only: [ :show, :update ], controller: :reservation_settings, path: "reservation-settings"
      resources :sections, only: [ :index, :create, :update, :destroy ], controller: :sections
      resources :tables, only: [ :index, :create, :update, :destroy ], controller: :tables
    end

    namespace :reservations do
      get :availability, to: "availability#index"
      resources :reservations, only: [ :index, :show, :create, :update ], controller: :reservations do
        member do
          patch :status, to: "reservations#update_status"
          post :extensions, to: "extensions#create"
        end
      end
    end
  end

  # 9. Recommendations
  resources :recommendations, only: [ :index, :show, :create, :update, :destroy ], controller: "restaurants/recommendations" do
    collection do
      patch :order, to: "restaurants/recommendations#update_order"
    end
  end

  # 10. Webhooks and Automation Endpoints
  namespace :webhooks do
    scope :onboarding, controller: :onboarding do
      post "validate-customer", action: :validate_customer
      post :register, action: :register
      post "customer-review", action: :customer_review
    end

    scope :vouchers, controller: :vouchers do
      post :distribute, action: :distribute
      get "customer-vouchers", action: :customer_vouchers
      get "batch-claim", action: :batch_claim
    end

    scope :reservations, controller: :reservations do
      post "reserve-table", action: :reserve_table
      get "", action: :index
      post "cancel-table", action: :cancel_table
    end

    post "pos-integrations/:brand/:restaurant_public_id", to: "pos_integrations#handle"

    get :recommendations, to: "recommendations#index"
  end

  # 11. Public Endpoints
  namespace :public do
    namespace :images do
      get "generate-image/:id", to: "voucher_images#show"
      get "generate-preview/:id", to: "voucher_images#preview"
    end
  end
end
