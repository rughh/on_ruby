require 'spec_helper'

describe 'Error pages', type: :request do
  # Shows errors like in production
  around do |example|
    config = Rails.application.env_config
    old = config.slice('action_dispatch.show_exceptions', 'action_dispatch.show_detailed_exceptions')
    config.merge!('action_dispatch.show_exceptions' => :all, 'action_dispatch.show_detailed_exceptions' => false)
    example.run
  ensure
    config.merge!(old)
  end

  def expect_page(status, bird, text)
    expect(response).to have_http_status(status)
    expect(response.body).to include("bullfinch_#{bird}", text)
    expect(response.body).not_to match(/translation[_ ]missing/i)
  end

  it 'shows a page for everything that does not exist', :aggregate_failures do
    %w[/events/nothing-1 /topics/nothing-1 /nowhere /nowhere/else].each do |path|
      get "/en#{path}"

      expect_page(404, 'curious', 'There is nothing here')
    end
  end

  it 'also covers the admin area' do
    get '/admin/nowhere', headers: { 'Accept-Language' => 'en' }

    expect_page(404, 'curious', 'There is nothing here')
  end

  it 'speaks every language', :aggregate_failures do
    texts = I18n.available_locales.map do |locale|
      get "/#{locale}/nowhere"
      expect(response.body).to include(%(href="/#{locale}"))
      expect_page(404, 'curious', I18n.t('design_2026.errors.404.title', locale:))
      Nokogiri::HTML(response.body).at_css('h1').text
    end

    expect(texts.uniq.size).to eq(4)
  end

  it 'only sends the status if nobody can see the page', :aggregate_failures do
    get '/events/nothing-1.json'
    expect(response).to have_http_status(:not_found)
    expect(response.body).to be_empty

    get '/apple-touch-icon.png'
    expect(response).to have_http_status(:not_found)
    expect(response.body).to be_empty
  end

  it 'explains forms that were open for too long', :aggregate_failures do
    ActionController::Base.allow_forgery_protection = true
    post email_login_path, params: { email: 'ada@example.com' }, headers: { 'Accept-Language' => 'en' }

    expect_page(422, 'nap', 'open for too long')
  ensure
    ActionController::Base.allow_forgery_protection = false
  end

  it 'explains requests that make no sense', :aggregate_failures do
    get '/events?page[=1&locale=%E2%80'

    expect_page(400, 'dizzy', 'nicht verstanden')
  end

  it 'admits our own errors, even without the database', :aggregate_failures do
    allow(Event).to receive(:current).and_raise(ActiveRecord::ConnectionNotEstablished)
    allow(User).to receive(:find_by).and_raise(ActiveRecord::ConnectionNotEstablished)
    get root_path(locale: 'en')

    expect_page(500, 'flap', 'Something went wrong')
  end

  it 'has a last resort', :aggregate_failures do
    allow(Event).to receive(:current).and_raise('broken')
    allow(ErrorsController).to receive(:action).and_raise('this too')
    get root_path

    expect(response).to have_http_status(:internal_server_error)
    expect(response.body).to include('Something went wrong', 'data:image/png')
  end
end
