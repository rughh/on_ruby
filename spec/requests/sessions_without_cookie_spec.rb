require 'spec_helper'

describe 'Session cookie', type: :request do
  # Like in production, the forms have no tokens in the tests otherwise
  around do |example|
    ActionController::Base.allow_forgery_protection = true
    example.run
  ensure
    ActionController::Base.allow_forgery_protection = false
  end

  let(:event) { create(:event, date: 2.days.from_now, location: create(:location)) }
  let(:topic) { create(:topic, event:) }

  [false, true].each do |design|
    it "is not set for visitors, #{design ? 'new' : 'old'} design", :aggregate_failures do
      Whitelabel.labels.each { |label| allow(label).to receive(:design_2026?).and_return(design) }
      paths = ['/', '/en', '/auth', events_path, topics_path, users_path, locations_path, none_locations_path]
      paths += [event, topic, event.location, event.user].map { |record| polymorphic_path(record) }

      [*paths, 'http://www.onruby.eu/'].each do |path|
        get path

        expect(response).to be_ok, path
        expect(response.headers['Set-Cookie']).to be_nil, path
        expect(response.body).not_to match(/csrf-token|authenticity_token/), path
      end
    end
  end

  it 'still protects the forms of people who are signed in', :aggregate_failures do
    user = login_as(create(:user))
    get new_topic_path
    token = Nokogiri::HTML(response.body).at_css('form[action="/topics"] [name=authenticity_token]')[:value]
    topic = { name: 'Ractors', description: 'x', proposal_type: 'proposal' }

    expect { post topics_path, params: { topic: } }.not_to change(Topic, :count)
    expect(response).to have_http_status(:unprocessable_content)

    expect { post topics_path, params: { topic:, authenticity_token: token } }.to change(user.topics, :count).by(1)
  end

  describe 'starting a sign-in' do
    before { OmniAuth.config.test_mode = false }

    def start(**headers)
      post '/auth/email', headers: headers.transform_keys { |name| name.to_s.tr('_', '-') }
      URI.parse(response.location).path
    end

    it 'works from our own pages', :aggregate_failures do
      expect(start('Sec-Fetch-Site': 'same-origin')).to eq('/sessions/email')
      expect(start(Origin: 'http://hamburg.onruby.test')).to eq('/sessions/email')
    end

    it 'keeps the language and the event for the email', :aggregate_failures do
      { '/en/events' => '/en/sessions/email', '/en' => '/en/sessions/email', '/fr/x' => '/sessions/email', '//evil.example' => '/sessions/email' }.each do |origin, path|
        post "/auth/email?#{{ origin:, attend: 'x-1' }.to_query}", headers: { 'Sec-Fetch-Site' => 'same-origin' }

        expect(response.location).to eq("#{path}?attend=x-1")
      end
    end

    it 'does not work from anywhere else', :aggregate_failures do
      [
        {},
        { Origin: 'https://evil.example' },
        { Origin: 'null' },
        { Origin: 'http://berlin.onruby.test' },
        { Origin: 'http://hamburg.onruby.test.evil.example' },
        *%w[cross-site same-site none].map { |site| { 'Sec-Fetch-Site': site, Origin: 'http://hamburg.onruby.test' } }
      ].each do |headers|
        expect(start(**headers)).to eq('/auth/failure'), headers.to_s
      end
    end

    it 'does not work with a link' do
      get '/auth/email', headers: { 'Sec-Fetch-Site' => 'same-origin' }

      expect(response).to have_http_status(:not_found)
    end
  end
end
