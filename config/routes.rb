Rails.application.routes.draw do
  use_doorkeeper do
    skip_controllers :applications, :authorized_applications, :token_info
    controllers tokens: "oauth/tokens"
  end
  match "mcp", to: "mcp#handle", via: %i[ get post delete ]
  post "oauth/register", to: "oauth/registrations#create", as: :oauth_registration
  scope ".well-known", controller: :well_known do
    get "oauth-authorization-server", action: :oauth_authorization_server
    get "oauth-protected-resource", action: :oauth_protected_resource
    get "oauth-protected-resource/mcp", action: :oauth_protected_resource
  end
  get "privacy", to: "privacy#show"
  get "terms", to: "terms#show"
  get "pricing", to: "pricing#show"

  resource :session, only: %i[ create destroy ]
  get "login", to: "sessions#new", as: :new_session

  get "register", to: "registrations#choice", as: :new_registration
  get "register/email", to: "registrations#new", as: :new_email_registration
  post "register/email", to: "registrations#create", as: :registration
  get "register/no_email", to: "no_email_registrations#new", as: :new_no_email_registration
  post "register/no_email", to: "no_email_registrations#create", as: :no_email_registration
  resource :no_email_recovery_codes, only: %i[ show update ], path: "register/no_email/codes",
    controller: "no_email_registrations/recovery_codes"

  resources :confirmations, param: :token, only: %i[ new create show ]
  resources :passwords, param: :token
  resource :recovery, only: :create, path: "recover"
  get "recover", to: "recoveries#new", as: :new_recovery
  namespace :settings do
    resource :account, only: %i[ show update destroy ] do
      scope module: :account do
        resource :password, only: :update
        resources :sessions, only: :destroy
        resource :other_sessions, only: :destroy
        resource :export, only: :show
        resource :recovery_codes, only: :create
      end
    end
    resources :connected_apps, only: %i[ index destroy ]
    resource :ai, only: %i[ show update ], controller: "ai"
    resource :notifications, only: %i[ show update ] do
      get :unsubscribe
      post :unsubscribe, action: :confirm_unsubscribe
    end
  end
  get "oauth/authorized_applications", to: redirect("/settings/connected_apps")
  namespace :admin do
    root "error_reports#index"
    resources :error_reports, only: :index
    resources :users, only: :index
    resources :agent_requests, only: %i[ index show ]
    resources :failed_jobs, only: :index
  end
  resource :agent, only: :create
  resources :chats, only: %i[ index show ], controller: "agents"
  resources :trackers, only: :index do
    resource :subscription, only: %i[ create destroy ], module: :trackers
  end
  post "getting_started/skip", to: "habits#skip_getting_started", as: :skip_getting_started
  post "getting_started/:step/skip", to: "habits#skip_getting_started_step",
    as: :skip_getting_started_step
  resources :entries, only: %i[ new create show edit update destroy ]
  resource :finance, only: :show, controller: "finance" do
    resource :activation, only: %i[ create destroy ], module: :finance
    get :budget
    patch :budget, action: :update_budget
  end
  # Define your application routes per the DSL in https://guides.rubyonrails.org/routing.html

  # Reveal health status on /up that returns 200 if the app boots with no exceptions, otherwise 500.
  # Can be used by load balancers and uptime monitors to verify that the app is live.
  get "up" => "rails/health#show", as: :rails_health_check

  get "manifest" => "rails/pwa#manifest", as: :pwa_manifest
  # get "service-worker" => "rails/pwa#service_worker", as: :pwa_service_worker

  # Defines the root path route ("/")
  root "habits#show"
end
