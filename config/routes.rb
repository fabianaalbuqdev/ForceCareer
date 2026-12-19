Rails.application.routes.draw do
  root "home#index"
  resource :profile, path: "perfil", only: %i[show update destroy] do
    resources :entries, only: %i[create update destroy]
    resources :resumes, only: %i[create destroy] do
      member do
        post :download
        patch :review
        patch :activate
        post :retry_read
      end
    end
  end
  resources :opportunities, path: "oportunidades", path_names: { new: "nova", edit: "editar" } do
    collection do
      post :search
      patch :toggle_source
    end
    patch :organize, on: :member
  end
  get "candidaturas", to: "home#preview", as: :applications
  get "capacitacoes", to: "opportunities#index", as: :learning
  get "compatibilidade", to: "home#preview", as: :compatibility
  get "automatizacoes", to: "home#preview", as: :automations
  get "configuracoes", to: "home#preview", as: :settings
  get "up" => "rails/health#show", as: :rails_health_check
end
