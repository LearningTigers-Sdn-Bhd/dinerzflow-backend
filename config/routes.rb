Rails.application.routes.draw do
  namespace :api do
    namespace :v1 do
      scope module: :restaurants do
        resources :restaurants do
          member do
            patch :restore
            delete :force_delete
          end
          resources :vouchers do
            member do
              patch :restore
              delete :force_delete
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
        get 'auth/me', to: 'users/profile#show'
        patch 'auth/profile_image', to: 'users/profile_images#update'
        post 'auth/refresh', to: 'users/refresh#create'
      end

      resources :user_sessions, only: [:index, :destroy], controller: 'users/user_sessions'
    end
  end

  devise_for :users,
    path: 'api/v1/auth',
    path_names: {
      sign_in: 'login',
      sign_out: 'logout',
      registration: 'register',
      sign_up: 'sign_up'
    },
    controllers: {
      sessions: 'api/v1/users/sessions',
      registrations: 'api/v1/users/registrations'
    }

  mount Rswag::Ui::Engine => '/api-docs'
  mount Rswag::Api::Engine => '/api-docs'
  # Define your application routes per the DSL in https://guides.rubyonrails.org/routing.html

  # Reveal health status on /up that returns 200 if the app boots with no exceptions, otherwise 500.
  # Can be used by load balancers and uptime monitors to verify that the app is live.
  get "up" => "rails/health#show", as: :rails_health_check

  # Defines the root path route ("/")
  # root "posts#index"
end
