Rails.application.routes.draw do
  # Devise routes (not used for API, kept for compatibility)
  devise_for :users, skip: :all

  # API routes
  namespace :api do
    namespace :v1 do
      # Authentication
      post "auth/register", to: "auth#register"
      post "auth/login", to: "auth#login"
      delete "auth/logout", to: "auth#logout"
      get "auth/me", to: "auth#me"

      # Sellers (public browsing)
      resources :sellers, only: [ :index, :show ] do
        collection do
          get :nearby
        end
        member do
          get :menus, to: "menus#seller_menus"
        end
      end

      # Menus (public browsing)
      resources :menus, only: [ :index, :show ] do
        collection do
          get :available_today
        end
      end

      # Seller management (authenticated sellers only)
      namespace :seller do
        resource :profile, only: [ :show, :create, :update, :destroy ]

        # Resumo do dia da tela "Minha loja"
        resource :dashboard, only: [ :show ]

        resources :dishes, only: [ :index, :show, :create, :update, :destroy ] do
          collection do
            get :favorites_stats
          end
        end

        resources :weekly_menus, only: [ :index, :show, :create, :update, :destroy ] do
          member do
            post :add_dish
            delete "remove_dish/:dish_id", to: "weekly_menus#remove_dish", as: :remove_dish
            post :duplicate
            get :whatsapp_text

            # Baixa de quantidade: "vendi 3" (sold) ou "sobraram 5" / "acabou"
            # (remaining_quantity).
            patch "dishes/:dish_id/quantity", to: "weekly_menu_dishes#update", as: :dish_quantity
          end
        end

        resources :selling_locations, only: [ :index, :show, :create, :update, :destroy ] do
          member do
            post :arrive
            post :leave
          end
        end

        # Posicao ao vivo do ambulante. O turno continua sendo aberto e fechado
        # por selling_locations#arrive / #leave.
        resource :position, only: [ :show, :update ], controller: "positions"
      end

      # Favorites
      resources :favorites, only: [ :index, :create, :destroy ] do
        collection do
          get :dishes
          get :sellers
          delete :remove
          get :check
        end
      end

      # Device Tokens (for push notifications)
      resources :device_tokens, only: [ :index, :create, :destroy ] do
        collection do
          post :deactivate_all
        end
      end

      # Notification Preferences
      resource :notification_preferences, only: [ :show, :update ]

      # Map endpoints (GeoJSON-compatible)
      get "map/sellers", to: "map#sellers"
      get "map/bounds", to: "map#bounds"

      # Reviews
      resources :sellers, only: [] do
        resources :reviews, only: [ :index, :create ]
      end

      resources :reviews, only: [ :show, :update, :destroy ] do
        member do
          post :flag
          post :helpful
        end
      end

      # Admin routes
      namespace :admin do
        resources :reviews, only: [ :index, :show ] do
          member do
            post :approve
            post :remove
          end
        end
      end
    end
  end

  # Health check
  get "up" => "rails/health#show", as: :rails_health_check

  # Site publico (BRES-114). Fora do namespace api/v1, que fica intocado.
  # `module: "web"` resolve para Web::PagesController etc. sem prefixo na URL.
  scope module: "web" do
    root "pages#home"

    get "vender", to: "pages#vender", as: :vender
    get "app", to: "pages#app", as: :app
    get "privacidade", to: "pages#privacidade", as: :privacidade
    get "privacidade/o-que-aparece-de-voce", to: "pages#privacidade_marmiteiro", as: :privacidade_marmiteiro
    get "termos", to: "pages#termos", as: :termos

    get "m/:slug", to: "sellers#show", as: :seller
    get "m/:slug/agora", to: "sellers#agora", as: :seller_agora
    get "m/:slug/zap", to: "sellers#zap", as: :seller_zap
    get "m/:slug/avaliacoes", to: "sellers#avaliacoes", as: :seller_avaliacoes

    get "sitemap.xml", to: "sitemaps#show", as: :sitemap, defaults: { format: "xml" }
  end
end
