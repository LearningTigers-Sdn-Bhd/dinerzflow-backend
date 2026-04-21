# frozen_string_literal: true

Rails.application.routes.draw do
  namespace :api do
    namespace :v1 do
      scope module: :restaurants do
        resources :restaurants do
          member do
            patch :restore
            delete :force_delete
            get :show_custom_labels
          end
          collection do
            post :bulk_archive
            post :bulk_restore
            delete :bulk_force_delete
          end
          resources :restaurant_features, path: :features, only: [ :index, :show, :create, :update, :destroy ]
          resources :webhook_endpoints, only: [ :index, :show ], param: :slug
          resources :outbound_endpoints, only: [ :index ] do
            patch :update, on: :collection
          end
          resources :voucher_batches, path: "vouchers/voucher_batches", module: :vouchers, only: [ :index, :show ] do
            member do
              post :resend
            end
            collection do
              post :bulk_resend
            end
          end

          resources :vouchers, module: :vouchers do
            collection do
              get "endpoints", to: "endpoints#index"
              get "endpoints/:slug", to: "endpoints#show", as: :endpoint
              post :bulk_archive
              post :bulk_restore
              post :bulk_toggle_public
              delete :bulk_force_delete

              get :analytics, to: "analytics#index"

              # Authenticated Distribution (for system/staff use)
              post :distribute, to: "distributions#distribute"
              get :customer_vouchers, to: "customer_vouchers#index"
              get :ownership
            end

            member do
              patch :restore
              delete :force_delete
            end
          end

          resources :customers, module: :customers do
            collection do
              post :bulk_archive
              post :bulk_restore
              delete :bulk_force_delete
              resources :export_spreadsheets, only: [ :index, :create, :show ]
              resource :import_spreadsheets, only: [ :create ] do
                post :validate
              end
            end
            member do
              patch :restore
              delete :force_delete
              post :assign_label
              delete :remove_label
            end
            resources :customer_logs, only: [ :index, :create ]
            resources :customer_loyalty_points, only: [ :index ]
            resources :customer_reviews, only: [ :index, :show ]
          end

          scope module: :reservations do
            resources :reservations, only: [ :index, :show, :create, :update, :destroy ] do
              member do
                patch :extend_duration
              end
              collection do
                resource :config, only: [ :show, :update ], controller: "table_reservation_configs", as: :table_reservation_config
                post :suggest_tables
              end
            end

            resources :sections, only: [ :index, :create, :update, :destroy ] do
              resources :tables, only: [ :index, :create, :update, :destroy ]
            end
          end

          resources :restaurant_recommendations, path: :recommendations, only: [ :index, :show, :create, :update, :destroy ] do
            collection do
              patch :reorder
            end
          end
        end

        resources :restaurant_assignments do
          collection do
            get :available_users
            post :create_member
          end
        end
      end

      # Public API Docs
      namespace :apidocs do
        resources :restaurants, only: [ :show ] do
          resources :voucher_endpoints, only: [ :index, :show ]
        end
      end

      # Centralized Webhooks (for n8n/external use)
      namespace :webhooks do
        resource :onboarding, only: [], controller: "onboarding" do
          post :validate_customer
          post :register
          post :customer_review
        end
        resource :vouchers, only: [], controller: "vouchers" do
          post :auto_distribute
          post :auto_distribute_all
          post :bulk_distribute
          post :fetch_customer_vouchers
          post :claim_batch
        end
        resource :reservations, only: [], controller: "reservations" do
          post :auto_book
          post :book_init
          post :fetch
          patch :cancel
        end
        resources :recommendations, only: [ :index ], controller: "recommendations"
      end

      devise_scope :user do
        get "auth/me", to: "users/profile#show"
        patch "auth/profile_image", to: "users/profile_images#update"
        post "auth/refresh", to: "users/refresh#create"
      end

      resources :user_sessions, only: [ :index, :destroy ], controller: "users/user_sessions"
      resources :api_keys, only: [ :index, :create, :destroy ] do
        member do
          post :reveal
        end
      end

      namespace :dashboard do
        get :overview, to: "overviews#index"
      end

      get "vouchers/verify", to: "vouchers#verify"
      post "vouchers/redeem", to: "vouchers#redeem"
      get "vouchers/analytics", to: "vouchers#analytics"

      # Public Endpoints
      scope module: :public do
        # Voucher Image Generation
        get "generate-image/:id", to: "voucher_images#show"
        get "generate-preview/:id", to: "voucher_images#preview"
      end
    end
  end

  devise_for :users,
    path: "api/v1/auth",
    path_names: {
      sign_in: "login",
      sign_out: "logout",
      registration: "register",
      sign_up: "sign_up"
    },
    controllers: {
      sessions: "api/v1/users/sessions",
      registrations: "api/v1/users/registrations"
    }

  mount Rswag::Ui::Engine => "/api-docs"
  mount Rswag::Api::Engine => "/api-docs"

  get "up" => "rails/health#show", as: :rails_health_check
end
