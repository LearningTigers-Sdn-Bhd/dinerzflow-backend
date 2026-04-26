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

      # Public Endpoints
      scope module: :public do
        # Voucher Image Generation
        get "generate-image/:id", to: "voucher_images#show"
        get "generate-preview/:id", to: "voucher_images#preview"
      end
    end

    draw(:v2)
  end

  devise_for :users,
    skip: [ :sessions, :registrations ],
    controllers: {
      sessions: "api/v1/users/sessions",
      registrations: "api/v1/users/registrations"
    }

  # V1 Auth explicit routes
  devise_scope :user do
    post "api/v1/auth/login", to: "api/v1/users/sessions#create"
    delete "api/v1/auth/logout", to: "api/v1/users/sessions#destroy"
    post "api/v1/auth/register", to: "api/v1/users/registrations#create"
  end

  get "up" => "rails/health#show", as: :rails_health_check
end
