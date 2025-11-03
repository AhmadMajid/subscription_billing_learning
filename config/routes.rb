Rails.application.routes.draw do
  mount Rswag::Ui::Engine => '/api-docs'
  mount Rswag::Api::Engine => '/api-docs'
  # Sidekiq Web UI (in production, protect this with authentication)
  require 'sidekiq/web'
  mount Sidekiq::Web => '/sidekiq'

  # Define your application routes per the DSL in https://guides.rubyonrails.org/routing.html

  # Reveal health status on /up that returns 200 if the app boots with no exceptions, otherwise 500.
  # Can be used by load balancers and uptime monitors to verify that the app is live.
  get "up" => "rails/health#show", as: :rails_health_check

  # Custom health check endpoints
  get '/health', to: 'health#show'
  get '/health/readiness', to: 'health#readiness'
  get '/health/liveness', to: 'health#liveness'
  get '/health/metrics', to: 'health#metrics'

  # Authentication routes
  post '/login', to: 'sessions#create'
  delete '/logout', to: 'sessions#destroy'
  get '/me', to: 'sessions#show'

  # Registration routes
  post '/signup', to: 'registrations#create'

  # Password management routes
  post '/password/reset-request', to: 'passwords#reset_request'
  post '/password/change', to: 'passwords#change'

  # RESTful resource routes
  resources :tenants, only: [:show, :update, :destroy]
  resources :users
  resources :plans
  resources :subscriptions do
    member do
      post :reactivate
    end
  end

  # Defines the root path route ("/")
  # root "posts#index"
end
