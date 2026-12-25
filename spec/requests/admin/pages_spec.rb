require 'spec_helper'

describe 'Admin pages', type: :request do
  let(:berlin) { Whitelabel.label_for('berlin') }

  # Not a let, because it has to change with every request
  def page = Nokogiri::HTML(response.body)

  def in_berlin
    Whitelabel.label = berlin
    yield
  ensure
    Whitelabel.label = Whitelabel.label_for('hamburg')
  end

  def create_records
    event = create(:event_with_participants, location: create(:location))
    create(:topic, event:)
    create(:material, event:, topic: create(:topic, event:))
    create(:highlight)
    create(:job)
    create(:like)
    create(:authorization)
    DiscordGuild.create!(label: 'hamburg', guild_id: '1', name: 'Ruby')
  end

  # Every link in the navigation, and every link in the lists behind it
  def visit_all(root)
    get root
    lists = page.css('.tabs a').pluck('href')
    records = lists.flat_map do |path|
      get path
      expect(response).to be_ok, path
      page.css('main a').pluck('href').select { |href| href.start_with?(root) }
    end
    records.uniq.each do |path|
      get path
      expect(response).to be_ok, path
    end
    [lists, records]
  end

  it 'renders all pages for admins', :aggregate_failures do
    sign_in_via_github(admin: true)
    create_records

    lists, records = visit_all('/admin')

    expect(lists.size).to eq(8)
    expect(records).to include(*%w[events topics locations materials highlights jobs].map { |name| "/admin/#{name}/new" })
  end

  it 'renders all pages for super admins', :aggregate_failures do
    sign_in_via_github(super_admin: true)
    create_records

    expect(visit_all('/super_admin').first.size).to eq(10)
  end

  it 'is in English and uses the new design for every admin', :aggregate_failures do
    sign_in_via_github(admin: true)

    get '/admin', headers: { 'Accept-Language' => 'de' }

    expect(response.body).to include('<html lang="en">', 'design_2026', 'New event')
    expect(response.body).not_to include('/super_admin')
  end

  it 'shows what is wrong with the input', :aggregate_failures do
    sign_in_via_github(admin: true)

    post '/admin/jobs', params: { job: { name: '', url: 'https://example.com', location_id: '' } }

    expect(response).to have_http_status(:unprocessable_content)
    expect(page.css('[aria-invalid]').pluck('name')).to contain_exactly('job[name]', 'job[location_id]')
  end

  it 'searches' do
    sign_in_via_github(admin: true)
    create(:location, name: '100% Ruby')
    create(:location, name: 'Betahaus')

    get '/admin/locations', params: { q: '100% r' }

    expect(page.css('.table td:first-child').map(&:text)).to eq(['100% Ruby'])
  end

  it 'understands the suggestions for people' do
    sign_in_via_github(admin: true)
    user = create(:user, name: 'Ada (1815)')

    post '/admin/topics', params: { topic: { name: 'Engines', description: 'x', proposal_type: 'proposal', user_id: "Ada (1815) (#{user.id})" } }

    expect(Topic.last.user).to eq(user)
  end

  it 'copies the last event', :aggregate_failures do
    sign_in_via_github(admin: true)
    create(:event, description: 'As always')

    expect { post '/admin/events/duplicate' }.to change(Event, :count).by(1)
    expect(response).to redirect_to(edit_admin_event_path(Event.last))

    # There is already one for that month
    expect { post '/admin/events/duplicate' }.not_to change(Event, :count)
    expect(response).to redirect_to(admin_events_path)
  end

  it 'does not find records of other communities', :aggregate_failures do
    sign_in_via_github(admin: true)
    event = in_berlin { create(:event, name: 'Berlin only') }

    get '/admin/events', params: { community: 'berlin' }
    expect(response.body).not_to include('Berlin only')

    get "/admin/events/#{event.to_param}"
    expect(response).to have_http_status(:not_found)

    delete "/admin/events/#{event.to_param}"
    expect(response).to have_http_status(:not_found)
  end

  context 'with the records of another community' do
    before { sign_in_via_github(super_admin: true) }

    it 'shows them with their associations and filters them', :aggregate_failures do
      in_berlin { create(:event, name: 'Berlin only', location: create(:location, name: 'Betahaus', label: 'berlin')) }
      create(:event, name: 'Hamburg only')

      get '/super_admin/events'
      expect(page.css('.table').text).to include('Berlin only', 'Betahaus', 'Hamburg only')

      get '/super_admin/events', params: { community: 'berlin' }
      expect(page.css('.table').text).to include('Berlin only')
      expect(page.css('.table').text).not_to include('Hamburg only')
    end

    it 'offers only the locations of the same community', :aggregate_failures do
      event = in_berlin { create(:event, location: create(:location, name: 'Betahaus', label: 'berlin')) }
      create(:location, name: 'Elbphilharmonie')

      get "/super_admin/events/#{event.to_param}/edit"

      expect(page.css('select option').map(&:text)).to include('Betahaus')
      expect(page.css('select option').map(&:text)).not_to include('Elbphilharmonie')
    end

    it 'adds new ones to the chosen community' do
      post '/super_admin/highlights', params: {
        community: 'berlin',
        highlight: { description: 'Euruko', url: 'https://euruko.org', start_at: 1.day.ago, end_at: 1.day.from_now },
      }

      expect(Highlight.unscoped.last.label).to eq('berlin')
    end

    it 'connects proposals', :aggregate_failures do
      event, proposal = in_berlin { [create(:event), create(:proposal)] }

      post "/super_admin/events/#{event.to_param}/connect", params: { topic_id: proposal.id }

      expect(response).to redirect_to("/super_admin/events/#{event.to_param}")
      expect(proposal.reload.event_id).to eq(event.id)
    end

    it 'deletes sign-ups' do
      participant = in_berlin { create(:participant) }

      expect { delete "/super_admin/participants/#{participant.id}" }.to change(Participant, :count).by(-1)
    end
  end
end
