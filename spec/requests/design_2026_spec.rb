require 'spec_helper'

describe 'Design 2026', type: :request do
  let(:marker) { 'design_2026' }

  def get_home(**params)
    get root_url(subdomain: 'hamburg', **params)
    expect(response).to be_ok
    response.body
  end

  it 'keeps the old design for visitors' do
    expect(get_home).not_to include(marker)
  end

  it 'keeps the old design for users' do
    sign_in_via_github

    expect(get_home).not_to include(marker)
  end

  it 'keeps the old design for admins' do
    sign_in_via_github(admin: true)

    expect(get_home).not_to include(marker)
  end

  it 'does not change the other pages' do
    sign_in_via_github(admin: true, super_admin: true)
    get events_url(subdomain: 'hamburg')

    expect(response).to be_ok
    expect(response.body).not_to include(marker)
  end

  context 'with a super admin' do
    before { sign_in_via_github(admin: true, super_admin: true) }

    it 'shows the new design without a scheduled event', :aggregate_failures do
      body = get_home(locale: 'en')

      expect(body).to include(marker, 'Hamburg on Ruby', 'Propose a talk', 'Offer a location')
      expect(body).not_to include('class="details"')
    end

    it 'does not leak into the page cache for visitors' do
      get_home
      reset!

      expect(get_home).not_to include(marker)
    end

    it 'attaches the details of a scheduled event', :aggregate_failures do
      location = create(:location, street: 'Bärenweg', house_number: '1', zip: '20457', city: 'Hamburg')
      event = create(:event, date: 2.days.from_now, location:, description: "Hello\n\n# The evening\n\n* 19:00 Doors open")
      create(:topic, event:, name: 'Forking Rails')
      create(:participant, event:, user: create(:user, name: 'Ada'))

      body = get_home(locale: 'en')

      expect(body).to include('<h1>The evening</h1>', '<li>19:00 Doors open</li>', 'Forking Rails', 'Ada')
      expect(body).to include('One person is coming', event_path(event, format: :ics))
      expect(body).to include('destination=B%C3%A4renweg%201%2C%2020457%20Hamburg')
    end

    it 'copes with events without location or with a virtual one', :aggregate_failures do
      event = create(:event, date: 2.days.from_now, location: nil)
      expect(get_home(locale: 'en')).to include('Still looking for a location!')

      event.update!(location: create(:virtual_location, name: 'Jitsi'))
      expect(get_home(locale: 'en')).to include('Jitsi')
      expect(response.body).not_to include('Get directions')
    end

    it 'links speakers and venues', :aggregate_failures do
      speaker = create(:user, name: 'Ada <b>L.</b>')
      location = create(:location, name: 'Betahaus')
      create(:topic, event: create(:event, date: 10.days.ago, location:), user: speaker)
      create(:topic, user: speaker, event: nil, proposal_type: 'proposal')

      name = 'Ada &lt;b&gt;L.&lt;/b&gt;'
      expect(get_home(locale: 'en')).to include(
        %(<p class="meta"><a href="#{user_path(speaker)}">#{name}</a></p>),
        %(<a href="#{user_path(speaker)}">#{name}</a> wants to give this talk),
        %(<a href="#{location_path(location)}">Betahaus</a>)
      )
    end

    it 'shows dates day first and on a 24 hour clock', :aggregate_failures do
      travel_to Time.zone.local(2027, 1, 4, 12) do
        create(:event, date: Time.zone.local(2027, 1, 13, 19))

        expect(get_home(locale: 'en')).to include('Wednesday, 13 January, 19:00')
        expect(get_home(locale: 'de')).to include('Mittwoch, 13. Januar, 19:00')
      end
    end

    it 'escapes the shortened talk descriptions' do
      create(:topic, event: create(:event, date: 10.days.ago), description: '&lt;script&gt;alert(1)&lt;/script&gt;')

      expect(get_home).not_to include('<script>alert(1)')
    end

    it 'lists recent meetups with their talks', :aggregate_failures do
      event = create(:event, date: 10.days.ago, limit: 20)
      create(:topic, event:, name: 'Encryption in Rails', description: 'A **bold** move')
      create(:participant, event:)

      body = get_home(locale: 'en')

      expect(body).to include('Encryption in Rails', 'A bold move', '1 of 20 seats')
    end
  end

  describe 'every community in every language' do
    it 'renders without missing translations', :aggregate_failures do
      sign_in_via_github(admin: true, super_admin: true)

      Whitelabel.labels.select(&:enabled?).each do |label|
        host! URI.parse(label.canonical_url).host
        # Sessions belong to a host
        sign_in_via_github

        I18n.available_locales.each do |locale|
          get root_url(locale:)

          expect(response).to be_ok, "#{label} #{locale}"
          expect(response.body).to include(marker), "#{label} #{locale}"
          expect(response.body).not_to match(/translation[_ ]missing/i), "#{label} #{locale}"
        end
      end
    end
  end
end
