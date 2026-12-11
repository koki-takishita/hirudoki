Rails.application.routes.draw do
  # Define your application routes per the DSL in https://guides.rubyonrails.org/routing.html

  # Reveal health status on /up that returns 200 if the app boots with no exceptions, otherwise 500.
  # Can be used by load balancers and uptime monitors to verify that the app is live.
  get "up" => "rails/health#show", as: :rails_health_check

  # Render dynamic PWA files from app/views/pwa/* (remember to link manifest in layouts/_head.html.erb)
  # get "manifest" => "rails/pwa#manifest", as: :pwa_manifest
  # get "service-worker" => "rails/pwa#service_worker", as: :pwa_service_worker

  # Defines the root path route ("/")
  # root "posts#index"
  root "daily_menus#index"
  resources :daily_menus, only: :show do
    resources :orders, only: %i[new create], module: :daily_menus
  end
  resource :session, only: %i[new create destroy]
  resource :user, only: %i[new create edit update]
  resolve("User") { [:user] }
  resource :mypage, only: :show
  resources :orders, only: %i[show edit update] do
    resource :cancellation, only: :create, module: :orders
    resource :review, only: %i[new create], module: :orders
  end
  resources :subscriptions, only: %i[index new create edit update]

  namespace :admin do
    root "orders#index"
    resource :session, only: %i[new create destroy]
    resources :orders, only: %i[index show update]
    resource :production_delivery_list, only: :show
    resources :subscription_order_generations, only: %i[new create]
    resources :bentos, except: :show
    resources :daily_menus, except: :show
    resources :delivery_areas, except: :show
    resources :users, only: %i[index show]
  end
end
