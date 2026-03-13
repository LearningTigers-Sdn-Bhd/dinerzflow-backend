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
          resources :restaurant_features, path: :features, only: [ :index, :show, :update, :destroy ]
          resources :vouchers do
            member do
              patch :restore
              delete :force_delete
            end
            collection do
              post :bulk_archive
              post :bulk_restore
              delete :bulk_force_delete

              scope module: :vouchers do
                post :auto_distribute, to: "webhook_distributions#auto_distribute"
                post :auto_distribute_all, to: "webhook_distributions#auto_distribute_all"
                post :redeem, to: "webhook_distributions#redeem"
              end
            end
          end

          resources :customers, module: :customers do
            member do
              patch :restore
              delete :force_delete
              post :assign_label
              delete :remove_label
            end
            resources :customer_logs, only: [ :index, :create ]
          end

          scope module: :reservations do
            resources :reservations, only: [ :index, :show, :create, :update, :destroy ] do
              collection do
                resource :config, only: [ :show, :update ], controller: "table_reservation_configs", as: :table_reservation_config
                post :suggest_tables
                post :auto_book, to: "webhook_reservations#auto_book"
                post :book_init, to: "webhook_reservations#book_init"
                get :fetch, to: "webhook_reservations#fetch"
                patch :cancel, to: "webhook_reservations#cancel"
              end
            end

            resources :sections, only: [ :index, :create, :update, :destroy ] do
              resources :tables, only: [ :index, :create, :update, :destroy ]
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

      devise_scope :user do
        get "auth/me", to: "users/profile#show"
        patch "auth/profile_image", to: "users/profile_images#update"
        post "auth/refresh", to: "users/refresh#create"
      end

      resources :user_sessions, only: [ :index, :destroy ], controller: "users/user_sessions"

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
