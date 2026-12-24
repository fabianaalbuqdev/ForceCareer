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
      post :register_source
    end
    patch :organize, on: :member
  end
  resources :applications, path: "candidaturas", only: %i[index show create update] do
    collection do
      post :review
      patch :answers
    end
  end
  get "capacitacoes", to: "opportunities#index", as: :learning
  get "compatibilidade", to: redirect("/oportunidades", status: 302), as: :compatibility
  get "automatizacoes", to: redirect("/configuracoes?section=automation", status: 302), as: :automations
  get "configuracoes", to: "home#settings", as: :settings
  get "up" => "rails/health#show", as: :rails_health_check
end
