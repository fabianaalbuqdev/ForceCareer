Rails.application.routes.draw do
  root "home#index"
  get "perfil", to: "home#preview", as: :profile
  get "oportunidades", to: "home#preview", as: :opportunities
  get "candidaturas", to: "home#preview", as: :applications
  get "capacitacoes", to: "home#preview", as: :learning
  get "compatibilidade", to: "home#preview", as: :compatibility
  get "automatizacoes", to: "home#preview", as: :automations
  get "configuracoes", to: "home#preview", as: :settings
  get "up" => "rails/health#show", as: :rails_health_check
end
