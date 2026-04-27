# frozen_string_literal: true

Rails.application.routes.draw do
  devise_for :users, skip: :all

  namespace :api do
    draw(:v2)
  end

  get "up" => "rails/health#show", as: :rails_health_check
end
