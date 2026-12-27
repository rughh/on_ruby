require 'spec_helper'

describe 'Discord installation', type: :request do
  let(:verifier) { Rails.application.message_verifier(:discord) }
  let(:admin) { create(:admin_user) }
  let(:return_to) { 'https://hamburg.onruby.de/admin/discord_guilds' }

  before do
    allow(DiscordApi).to receive(:config).and_return(
      { client_id: 'app', client_secret: 'secret', redirect_uri: 'http://www.onruby.test/discord/callback' }
    )
  end

  def state_for(user, **overrides)
    verifier.generate({ 'label' => 'hamburg', 'user_id' => user.id }.merge(overrides.stringify_keys))
  end

  describe 'admin page' do
    before { sign_in_via_github(admin: true) }

    it 'explains the feature and lists the servers of the label' do
      DiscordGuild.create!(label: 'hamburg', guild_id: '42', name: 'Ruby HH')
      DiscordGuild.create!(label: 'berlin', guild_id: '99', name: 'Ruby Berlin')

      get '/admin/discord_guilds'

      expect(response.body).to include('Manage Server', 'Ruby HH', 'href="/admin/discord_guilds/new"')
      expect(response.body).not_to include('Ruby Berlin')
    end

    it 'hides the connect button while the bot is not configured' do
      allow(DiscordApi).to receive(:config).and_return(nil)

      get '/admin/discord_guilds'

      expect(response.body).to include('credentials are not configured')
      expect(response.body).not_to include('href="/admin/discord_guilds/new"')
    end

    it 'sends admins to Discord with a signed state for their label' do
      get '/admin/discord_guilds/new'

      expect(response.location).to start_with('https://discord.com/oauth2/authorize?')
      state = Rack::Utils.parse_query(URI(response.location).query)['state']
      expect(verifier.verified(state)).to eq('label' => 'hamburg', 'user_id' => User.last.id)
    end

    it 'lets admins disconnect a server of their label only' do
      hamburg = DiscordGuild.create!(label: 'hamburg', guild_id: '42')
      berlin = DiscordGuild.create!(label: 'berlin', guild_id: '42')

      expect { delete "/admin/discord_guilds/#{berlin.id}" }.not_to change(DiscordGuild, :count)
      expect(response).to have_http_status(:not_found)

      delete "/admin/discord_guilds/#{hamburg.id}"
      expect(response).to redirect_to('/admin/discord_guilds')
      expect(DiscordGuild.all).to eq([berlin])
    end
  end

  it 'keeps the admin page from non-admins' do
    sign_in_via_github

    get '/admin/discord_guilds'

    expect(response).to redirect_to(root_path)
  end

  it 'rejects admins of another community' do
    get '/discord/callback', params: { code: 'abc', state: state_for(admin, label: 'berlin') }

    expect(response).to have_http_status(:forbidden)
  end

  it 'stores the guild Discord confirms for the code' do
    stub_request(:post, 'https://discord.com/api/v10/oauth2/token')
      .with(body: hash_including('code' => 'abc', 'client_secret' => 'secret'))
      .to_return(status: 200, body: { guild: { id: '42', name: 'Ruby HH' } }.to_json)

    get '/discord/callback', params: { code: 'abc', state: state_for(admin), guild_id: 'ignored' }

    expect(response).to redirect_to(return_to)
    expect(DiscordGuild.find_by(label: 'hamburg')).to have_attributes(guild_id: '42', name: 'Ruby HH')
  end

  it 'adds a further server to the label and refreshes a known one' do
    DiscordGuild.create!(label: 'hamburg', guild_id: '1', name: 'Ruby Europe')
    DiscordGuild.create!(label: 'hamburg', guild_id: '42', name: 'old name')
    stub_request(:post, 'https://discord.com/api/v10/oauth2/token')
      .to_return(status: 200, body: { guild: { id: '42', name: 'Ruby HH' } }.to_json)

    get '/discord/callback', params: { code: 'abc', state: state_for(admin) }

    expect(DiscordGuild.order(:guild_id).pluck(:guild_id, :name)).to eq([['1', 'Ruby Europe'], ['42', 'Ruby HH']])
  end

  it 'returns to the admin without changes when the install was cancelled' do
    get '/discord/callback', params: { error: 'access_denied', state: state_for(admin) }

    expect(response).to redirect_to(return_to)
    expect(DiscordGuild.count).to eq(0)
  end

  it "returns only to the label's canonical host, whatever the state carries" do
    get '/discord/callback', params: { state: state_for(admin, return_to: 'https://evil.example') }

    expect(response).to redirect_to(return_to)
  end

  it 'rejects a forged or missing state' do
    get '/discord/callback', params: { code: 'abc', state: 'forged' }
    expect(response).to have_http_status(:bad_request)

    get '/discord/callback', params: { code: 'abc' }
    expect(response).to have_http_status(:bad_request)
  end

  it 'rejects a state of a user who is not an admin' do
    get '/discord/callback', params: { code: 'abc', state: state_for(create(:user)) }

    expect(response).to have_http_status(:forbidden)
  end
end
