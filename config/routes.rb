Rails.application.routes.draw do
  root "pages#home"
  get "about" => "pages#about"
  resources :articles, only: %i[index show], param: :slug
  get "library", to: redirect("/articles")
  get "guides/:slug", to: redirect("/articles/%{slug}"), constraints: { slug: /[a-z0-9-]+/ }

  # Модуль В: экстренная помощь — без регистрации, в один клик
  get "sos" => "sos#show"

  # Модуль А: скрининг
  resources :assessments, only: %i[index show], param: :slug do
    get :progress, on: :member
    resources :attempts, only: :create
  end
  resources :attempts, only: :show do
    member do
      get :result
      patch :back
    end
    resources :answers, only: :create
  end

  # Модуль Б: игры-новеллы
  resources :stories, only: %i[index show], param: :slug do
    resources :playthroughs, only: :create
  end
  resources :playthroughs, only: :show do
    resources :choices, only: :create
  end

  # Модуль Г: личный кабинет
  get "cabinet" => "dashboard#show"
  # Ключ дневника объявлен раньше записей, иначе /journal/key совпадёт с /journal/:id
  resource :diary_key, only: %i[new create update destroy], path: "journal/key"
  resources :journal_entries, path: "journal"
  resource :account, only: %i[edit update destroy]

  resource :registration, only: %i[new create]
  resource :session
  resources :passwords, param: :token

  get "up" => "rails/health#show", as: :rails_health_check
end
