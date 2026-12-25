require 'spec_helper'

describe 'Locale', type: :request do
  let(:event) { create(:event) }

  def get_with(path, language)
    get path, headers: { 'Accept-Language' => language }
  end

  def page = Nokogiri::HTML(response.body)

  describe 'an address without a language' do
    it 'uses the first available language of the browser' do
      get_with '/', 'pl-PL, pl;q=0.9, en;q=0.8, *;q=0.5'

      expect(I18n.locale).to be(:pl)
    end

    it 'understands regions and prefers the order of the browser', :aggregate_failures do
      { 'es-MX' => :es, 'en,de' => :en, ', ,pl' => :pl, 'en-GB,de;q=0.5' => :en, 'fr;q=0.9,pl-PL;q=0.8,en;q=0.3' => :pl }.each do |language, locale|
        get_with '/', language
        expect(I18n.locale).to be(locale)
      end
    end

    it 'falls back to the default of the community', :aggregate_failures do
      [nil, '', 'fr-CH, fr;q=0.9, *;q=0.5'].each do |language|
        get_with '/', language
        expect(I18n.locale).to be(:de)
      end

      allow(Whitelabel.labels.first).to receive_messages(default_locale: :en)
      get '/'
      expect(I18n.locale).to be(:en)
    end

    it 'tells caches about it and does not set a cookie', :aggregate_failures do
      get_with '/events', 'en'

      expect(response.headers['Vary']).to include('Accept-Language')
      expect(response.headers['Set-Cookie'].to_s).not_to include('locale')
    end

    it 'keeps the links without a language' do
      event
      get_with '/events', 'en'

      expect(page.css('a').pluck('href')).to include(event_path(event), '/')
    end
  end

  describe 'an address with a language' do
    it 'wins over the browser', :aggregate_failures do
      get_with '/en/events', 'de'

      expect(I18n.locale).to be(:en)
      expect(response.body).to include('<html lang="en">')
      expect(response.headers['Vary'].to_s).not_to include('Accept-Language')
    end

    it 'keeps the language in the links, except for places that have none', :aggregate_failures do
      sign_in_via_github(admin: true)
      get "/es/events/#{event.to_param}"

      links = page.css('a').pluck('href')
      expect(links).to include("/es/users/#{event.user.to_param}", '/es#events', '/admin')
      expect(response.body).not_to include('locale=')
      expect(page.css('img').pluck('src').join).not_to include('/es/')
    end

    it 'keeps the language after sending a form' do
      sign_in_via_github
      post '/pl/topics', params: { topic: { name: 'Ractors', description: 'x', proposal_type: 'proposal' } }

      expect(response).to redirect_to("/pl/topics/#{Topic.last.to_param}")
    end

    it 'comes back to the language after signing in' do
      get '/en'

      expect(page.css('form[action*="/auth/github"]').first[:action]).to end_with("origin=#{CGI.escape('/en')}")
    end

    it 'does not know other languages', :aggregate_failures do
      ['/fr/events', '/enevents', '/EN/events'].each do |path|
        get path
        expect(response).to have_http_status(:not_found)
      end
    end
  end

  describe 'the languages of a page' do
    it 'are linked for search engines', :aggregate_failures do
      get "/en/events/#{event.to_param}"

      # The protocol comes from the request
      url = 'http://hamburg.onruby.de'
      alternates = page.css('link[rel=alternate][hreflang]').to_h { |link| [link[:hreflang], link[:href]] }
      expect(alternates).to eq(
        'x-default' => "#{url}/events/#{event.to_param}",
        **%w[de en es pl].index_with { |locale| "#{url}/#{locale}/events/#{event.to_param}" }
      )
      expect(page.at_css('link[rel=canonical]')[:href]).to eq(alternates['en'])
    end

    it 'are linked for the overview of all communities', :aggregate_failures do
      host! 'www.onruby.eu'
      get '/pl'

      expect(page.css('link[hreflang]').pluck('href')).to match_array(['', 'de', 'en', 'es', 'pl'].map { |locale| "http://www.onruby.eu/#{locale}" })
      expect(page.css('.dropdown-item, .menu__items a').pluck('href')).to all(start_with('/')).or all(start_with('http'))
    end

    it 'are cached apart from each other', :aggregate_failures do
      ActionController::Base.perform_caching = true
      ActionController::Base.cache_store = ActiveSupport::Cache::MemoryStore.new
      event

      get '/de'
      expect(page.css('a').pluck('href')).to include("/de/events/#{event.to_param}")
      get '/'
      expect(page.css('a').pluck('href')).to include("/events/#{event.to_param}")
    ensure
      ActionController::Base.perform_caching = false
      ActionController::Base.cache_store = Rails.cache
    end
  end

  describe 'old links and cookies' do
    it 'redirects to the new address', :aggregate_failures do
      {
        '/?locale=en' => '/en',
        '/locations?locale=en' => '/en/locations',
        '/events?locale=en&page=2' => '/en/events?page=2',
        '/events?host=evil.example&locale=es' => '/es/events?host=evil.example',
      }.each do |old, new|
        get old
        expect(response).to redirect_to(new)
        expect(response).to have_http_status(:moved_permanently)
      end
    end

    it 'ignores languages we do not have', :aggregate_failures do
      ['fr', '', '/proc/self/environ\u0000'].each do |locale|
        get '/', params: { locale: }
        expect(response).to be_ok
        expect(I18n.locale).to be(:de)
      end
    end

    it 'leaves places without languages alone' do
      sign_in_via_github(admin: true)
      get '/admin/events?locale=en'

      expect(response).to be_ok
    end

    it 'removes the cookie', :aggregate_failures do
      cookies[:locale] = 'pl'
      get '/'

      expect(I18n.locale).to be(:de)
      expect(cookies[:locale]).to be_blank
    end
  end
end
