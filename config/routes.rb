OnRuby::Application.routes.draw do
  namespace :admin do
    resources :events do
      post :duplicate, on: :collection
      post :connect, on: :member
    end
    resources :locations
    resources :topics
    resources :materials
    resources :highlights
    resources :jobs
    resources :discord_guilds, only: %i[index new destroy]
    resources :users

    root to: 'events#index'
  end
  namespace :super_admin do
    resources :events do
      post :duplicate, on: :collection
      post :connect, on: :member
    end
    resources :locations
    resources :topics
    resources :materials
    resources :highlights
    resources :jobs
    resources :authorizations
    resources :likes
    resources :participants
    resources :users

    root to: 'events#index'
  end

  get 'image/:timestamp/:model_name/:model_id/*filename' => 'images#show', as: :image_dispatch

  resource :sitemap, only: :show

  resources :users do
    get :calendar, on: :member
  end

  resources :locations do
    get :none, on: :collection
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
    get '/',                         to: 'sessions#index', as: :login
    get '/:provider/callback',       to: 'sessions#create', as: :provider_callback
    get '/failure',                  to: 'sessions#failure'
    get '/destroy_session',          to: 'sessions#destroy', as: :destroy_session
    get '/offline_login/:nickname',  to: 'sessions#offline_login' if Rails.env.development?
  end

  scope "/sessions" do
    get "/email", to: "sessions#email"
    post "/email_login", to: "sessions#email_login"
  end

  get '/discord/callback', to: 'discord#callback', as: :discord_callback

  # Nobody can sign in on the main domain, so super admins see the new landing page here
  get '/communities', to: 'labels#index', as: :communities

  constraints MainDomainConstraint.new do
    get '/', to: 'labels#index', as: :labels
  end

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

  root to: 'home#index'

  match '*path.php', via: :all, to: ->(_env) { [301, { 'Location' => 'http://www.youporn.com/' }, ['fuck yourself!']] }
  match '*path', via: :all, constraints: ->(request) { request.path !~ %r{\A/admin} }, to: ->(_env) { [404, { 'Content-Type' => 'text/html' }, ['not found']] }
end
