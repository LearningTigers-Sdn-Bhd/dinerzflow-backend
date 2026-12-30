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
      resources :redemptions, only: [ :create ], controller: "vouchers/redemptions"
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

  # 9. Point of Sale
  namespace :pos do
    resources :categories, only: [ :index, :create, :update, :destroy ]
    resources :items, only: [ :create, :update, :destroy ] do
      member do
        patch :availability
        put :image
        delete :image, action: :remove_image
      end
    end
    resources :orders, only: [ :index, :show, :create, :update ] do
      member do
        post :fire
        post :split
        post :merge
        put :member
        post :void
        put :discount
        delete :discount, action: :remove_discount
        post :payments, action: :pay
        post :refunds, action: :refund
      end
      resources :lines, only: [ :create, :update, :destroy ], controller: :order_lines
    end
    resource :offline_sales, only: :create, path: "offline-sales"
    resources :promotions, only: [ :index, :create, :update, :destroy ]
    resource :menu_import, only: :create, path: "menu-import"
    resource :members, only: [ :show, :create ]
    resources :kitchen_lines, only: [ :index, :update ], path: "kitchen-lines" do
      get :served, on: :collection
      post :dismiss, on: :member
    end
    resources :reservations, only: :index
    resources :shifts, only: [ :index, :create ] do
      get :current, on: :collection
      member do
        post :close
        post :movements
      end
    end
    get "reports/sales", to: "reports#sales"
    resources :registers, only: [ :index, :create, :update, :destroy ]
    resources :ingredients, only: [ :index, :create, :update, :destroy ] do
      member do
        get :movements
        post :movements, action: :adjust
      end
    end
    resources :suppliers, only: [ :index, :create, :update, :destroy ]
    resources :purchase_orders, only: [ :index, :create ], path: "purchase-orders" do
      member do
        post :receive
        post :cancel
      end
    end
    resource :payment_profile, only: [ :show, :update ], path: "payment-profile"
    resources :online_payments, only: [ :index, :create, :show, :destroy ], path: "online-payments" do
      member do
        post :retry
        post :handled
      end
    end
    resources :online_refunds, only: :index, path: "online-refunds" do
      post :handled, on: :member
    end
    resources :table_qr_codes, only: [ :index, :update ], path: "table-qr-codes"
    resource :live_ticket, only: :create, path: "live-ticket"
    resource :einvoice_profile, only: [ :show, :update ], path: "einvoice-profile"
    resources :einvoices, only: [ :index, :create ] do
      post :consolidate, on: :collection
      member do
        post :refresh
        post :cancel
        post :resend
      end
    end
  end

  # 10. Recommendations
  resources :recommendations, only: [ :index, :show, :create, :update, :destroy ], controller: "restaurants/recommendations" do
    collection do
      patch :order, to: "restaurants/recommendations#update_order"
    end
  end

  # 11. Webhooks and Automation Endpoints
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

    get :recommendations, to: "recommendations#index"
  end

  # 12. Public Endpoints
  namespace :public do
    namespace :pos do
      get "tables/:token", to: "tables#show"
      post "tables/:token/orders", to: "tables#order"
      post "tables/:token/payments", to: "tables#pay"
      get "tables/:token/payments/:id", to: "tables#payment"
      post "payment-webhooks/:token", to: "payment_webhooks#create", as: :payment_webhook
      get "receipts/:id", to: "receipts#show"
      post "receipts/:id/einvoice", to: "receipts#einvoice"
    end
    namespace :images do
      get "generate-image/:id", to: "voucher_images#show"
      get "generate-preview/:id", to: "voucher_images#preview"
    end
  end
end
