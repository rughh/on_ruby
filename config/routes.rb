OnRuby::Application.routes.draw do
  # The language is optional, event_path(event) must not take the event for it
  default_url_options path_params: { locale: nil }

  concern :event_tools do
    post :duplicate, on: :collection
    post :connect, on: :member
  end

  namespace :admin do
    resources :events, concerns: :event_tools
    resources :locations, :topics, :materials, :highlights, :jobs, except: :show
    resources :discord_guilds, only: %i[index new destroy]
    resources :users, only: %i[index edit update destroy]

    root to: 'events#index'
  end

  namespace :super_admin do
    resources :events, concerns: :event_tools
    resources :locations, :topics, :materials, :highlights, :jobs, except: :show
    resources :users, only: %i[index edit update destroy]
    resources :participants, :likes, :authorizations, only: %i[index destroy]

    root to: 'events#index'
  end

  get 'image/:timestamp/:model_name/:model_id/*filename' => 'images#show', as: :image_dispatch

  resource :sitemap, only: :show

  # With the language in the address (/en/events) or in the language of the browser (/events)
  scope '(:locale)', locale: Regexp.union(I18n.available_locales.map(&:to_s)) do
    resources :users do
      get :calendar, on: :member
    end

    resources :locations do
      get :none, on: :collection
      get :recent, on: :collection, constraints: { format: 'svg' }
    end

    resources :events, only: %i[index show] do
      resources :materials
      resources :topics
      resources :participants
    end

    resources :topics do
      resources :likes
    end

    scope '/auth' do
      get '/',                       to: 'sessions#index', as: :login
      get '/destroy_session',        to: 'sessions#destroy', as: :destroy_session
    end

    scope '/sessions' do
      get '/email', to: 'sessions#email'
      post '/email_login', to: 'sessions#email_login'
    end

    constraints MainDomainConstraint.new do
      get '/', to: 'labels#index', as: :labels
    end
    root to: 'home#index'
  end

  # OmniAuth doesn't know about languages
  scope '/auth' do
    get '/:provider/callback',       to: 'sessions#create', as: :provider_callback
    get '/failure',                  to: 'sessions#failure'
    get '/offline_login/:nickname',  to: 'sessions#offline_login' if Rails.env.development?
  end

  get '/discord/callback', to: 'discord#callback', as: :discord_callback

  scope '/api' do
    get '/', to: 'api#index', as: :api
  end

  scope path: '.well-known/rubyevents', defaults: { format: 'yml' }, constraints: { format: 'yml' } do
    get 'series', to: 'rubyevents#series', as: :rubyevents_series
    get 'event',  to: 'rubyevents#event',  as: :rubyevents_event
    get 'videos', to: 'rubyevents#videos', as: :rubyevents_videos
    get 'speakers', to: 'rubyevents#speakers', as: :rubyevents_speakers
    get 'sponsors', to: 'rubyevents#sponsors', as: :rubyevents_sponsors
  end

  match '*path.php', via: :all, to: ->(_env) { [301, { 'Location' => 'http://www.youporn.com/' }, ['fuck yourself!']] }
  match '*path', via: :all, constraints: ->(request) { request.path !~ %r{\A/admin} }, to: 'errors#not_found'
end
