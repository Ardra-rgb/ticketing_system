Rails.application.routes.draw do
  get "comments/create"
  get "registrations/new"
  resource :session
  resources :passwords, param: :token
  # Define your application routes per the DSL in https://guides.rubyonrails.org/routing.html
      get "tickets", to: "tickets#index"
      # Overall ticket activity is available to every signed-in user.
      get "ticket_trends", to: "ticket_trends#index", as: :ticket_trends
      # System-wide employee analytics and exports are guarded by the report controller.
      get "employee_performance", to: "employee_performances#index", as: :employee_performance
      get "employee_performance/export/:report",
          to: "employee_performances#export",
          as: :employee_performance_export
      get "tickets/new", to: "tickets#new"
      post "tickets", to: "tickets#create"
      get "tickets/:id", to: "tickets#show", as: :ticket

      patch "tickets/:id/assign",
      to: "tickets#assign",
      as: :assign_ticket

      get "sign_up", to: "registrations#new"
      post "sign_up", to: "registrations#create"
      
      patch "tickets/:id/update_status",
      to: "tickets#update_status",
      as: :update_status_ticket

      patch "tickets/:id/reject",
      to: "tickets#reject",
      as: :reject_ticket


      resources :users, only: [
        :index,
        :show,
        :new,
        :create,
        :edit,
        :update,
        :destroy
      ] do
        member do
          get :performance, to: "user_performances#show"
          patch :deactivate
          patch :reactivate
        end
      end
      resource :profile, only: [:show, :edit, :update]

      

      resources :tickets do
        resources :comments, only: [:create]
      end

      
  # Reveal health status on /up that returns 200 if the app boots with no exceptions, otherwise 500.
  # Can be used by load balancers and uptime monitors to verify that the app is live.
  get "up" => "rails/health#show", as: :rails_health_check

  # Render dynamic PWA files from app/views/pwa/* (remember to link manifest in application.html.erb)
  # get "manifest" => "rails/pwa#manifest", as: :pwa_manifest
  # get "service-worker" => "rails/pwa#service_worker", as: :pwa_service_worker

  # Defines the root path route ("/")
  # Defines the root path route ("/")
    root "tickets#index"
  end
