Rails.application.routes.draw do
  get "up" => "rails/health#show", as: :rails_health_check

  devise_for :users, skip: :all

  namespace :api do
    namespace :v1 do
      post "session", to: "sessions#create"
      get "session", to: "sessions#show"
      delete "session", to: "sessions#destroy"

      resources :employees, only: %i[index show create update] do
        resources :compensations, only: %i[index create] do
          post :corrections, on: :member
        end
      end

      get "dashboard", to: "dashboard#show"
      get "analytics/compensation", to: "analytics#show"
      get "departments", to: "reference_data#departments"
      get "designations", to: "reference_data#designations"
      get "countries", to: "reference_data#countries"
      get "currencies", to: "reference_data#currencies"
      resource :organization_settings, only: %i[show update]
      resources :exchange_rates, only: %i[index create]
      resources :audit_logs, only: :index
      post "imports/employees", to: "imports#create"
      get "exports/employees.csv", to: "exports#show"
    end
  end
end
